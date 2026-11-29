// Rules tests for M2's collections: subjects, topics, studyPlans and
// studySessions. Same setup as firestore.rules.test.ts, but its own
// emulator project so the files never clear each other's data.
//
// Run: npm run test:rules

import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {after, afterEach, before, describe, it} from "node:test";

import {
  RulesTestEnvironment,
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import {
  Timestamp,
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";

let env: RulesTestEnvironment;

const ME = "laila";
const OTHER = "migoo";

const db = (uid?: string) =>
  uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore();

// The data source adds these to every write.
const stamps = () => ({createdAt: serverTimestamp(), updatedAt: serverTimestamp()});

// Exactly what Subject.toFirestore() writes.
const subject = (over: Record<string, unknown> = {}) => ({
  name: "Physics",
  colorValue: 4282339765,
  examDate: Timestamp.fromDate(new Date("2026-12-10T07:00:00Z")),
  priority: 3,
  ...stamps(),
  ...over,
});

// Exactly what Topic.toFirestore() writes.
const topic = (over: Record<string, unknown> = {}) => ({
  subjectId: "physics",
  title: "Forces",
  difficulty: 3,
  estimatedMinutes: 180,
  status: "notStarted",
  completedMinutes: 0,
  ...stamps(),
  ...over,
});

// Exactly what PlanConstraints.toFirestore() writes.
const constraints = (over: Record<string, unknown> = {}) => ({
  minutesPerWeekday: {"1": 120, "2": 120, "3": 120, "4": 120, "6": 90, "7": 90},
  daysOff: [5],
  maxSessionMinutes: 45,
  breakMinutes: 10,
  ...over,
});

// Exactly what StudyPlan.toFirestore() writes.
const plan = (over: Record<string, unknown> = {}) => ({
  title: "Study plan",
  startDate: Timestamp.fromDate(new Date("2026-11-28T22:00:00Z")),
  endDate: Timestamp.fromDate(new Date("2026-12-08T22:00:00Z")),
  generatedBy: "ai",
  promptVersion: 1,
  status: "active",
  constraints: constraints(),
  ...stamps(),
  ...over,
});

// Exactly what StudySession.toFirestore() writes.
const session = (over: Record<string, unknown> = {}) => ({
  planId: "p1",
  subjectId: "physics",
  topicId: "forces",
  date: "2026-12-01",
  startAt: Timestamp.fromDate(new Date("2026-12-01T15:00:00Z")),
  plannedMinutes: 45,
  actualMinutes: 0,
  status: "planned",
  notes: "",
  ...stamps(),
  ...over,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "brainly-life-rules-m2",
    firestore: {
      rules: readFileSync(resolve(__dirname, "../../../firestore.rules"), "utf8"),
    },
  });
});

afterEach(async () => {
  await env.clearFirestore();
});

after(async () => {
  await env.cleanup();
});

describe("users/{uid}/subjects", () => {
  const path = `users/${ME}/subjects/physics`;

  it("I can create, read, update and delete my subject", async () => {
    await assertSucceeds(setDoc(doc(db(ME), path), subject()));
    await assertSucceeds(getDoc(doc(db(ME), path)));
    await assertSucceeds(updateDoc(doc(db(ME), path), {
      name: "Physics 2", priority: 1, updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(deleteDoc(doc(db(ME), path)));
  });

  it("another user or a signed-out user is refused", async () => {
    await assertFails(setDoc(doc(db(OTHER), path), subject()));
    await assertFails(getDoc(doc(db(OTHER), path)));
    await assertFails(setDoc(doc(db(), path), subject()));
  });

  it("bad shapes are refused", async () => {
    const bad = [
      subject({name: ""}),
      subject({name: "x".repeat(61)}),
      subject({priority: 0}),
      subject({priority: 4}),
      subject({examDate: "2026-12-10"}),
      subject({colorValue: "blue"}),
      subject({isAdmin: true}),
    ];
    for (const data of bad) {
      await assertFails(setDoc(doc(db(ME), path), data));
    }
  });

  it("createdAt cannot change", async () => {
    await assertSucceeds(setDoc(doc(db(ME), path), subject()));
    await assertFails(updateDoc(doc(db(ME), path), {
      createdAt: Timestamp.fromMillis(0),
    }));
  });
});

describe("users/{uid}/topics", () => {
  const path = `users/${ME}/topics/forces`;

  it("I can save my topic and its progress", async () => {
    await assertSucceeds(setDoc(doc(db(ME), path), topic()));
    await assertSucceeds(updateDoc(doc(db(ME), path), {
      completedMinutes: 45, status: "inProgress", updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(getDoc(doc(db(ME), path)));
  });

  it("bad topics are refused", async () => {
    const bad = [
      topic({title: ""}),
      topic({title: "x".repeat(101)}),
      topic({difficulty: 0}),
      topic({difficulty: 6}),
      topic({estimatedMinutes: 10}),
      topic({estimatedMinutes: 12001}),
      topic({completedMinutes: -1}),
      topic({status: "started"}),
      topic({subjectId: ""}),
      topic({extra: 1}),
    ];
    for (const data of bad) {
      await assertFails(setDoc(doc(db(ME), path), data));
    }
  });

  it("another user is refused", async () => {
    await assertFails(setDoc(doc(db(OTHER), path), topic()));
  });
});

describe("users/{uid}/studyPlans", () => {
  const path = `users/${ME}/studyPlans/p1`;

  it("I can save my plan and archive it later", async () => {
    await assertSucceeds(setDoc(doc(db(ME), path), plan()));
    await assertSucceeds(updateDoc(doc(db(ME), path), {
      status: "archived", updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(getDoc(doc(db(ME), path)));
  });

  it("only AI plans are accepted (Master Document v1.1)", async () => {
    await assertFails(setDoc(doc(db(ME), path), plan({generatedBy: "rules"})));
  });

  it("bad plans are refused", async () => {
    const bad = [
      plan({title: ""}),
      plan({status: "draft"}),
      plan({promptVersion: 0}),
      plan({endDate: Timestamp.fromDate(new Date("2026-11-01T00:00:00Z"))}),
      plan({constraints: constraints({maxSessionMinutes: 5})}),
      plan({constraints: constraints({maxSessionMinutes: 181})}),
      plan({constraints: constraints({minutesPerWeekday: {"8": 60}})}),
      plan({constraints: constraints({extra: true})}),
      plan({constraints: "none"}),
      plan({owner: "someone"}),
    ];
    for (const data of bad) {
      await assertFails(setDoc(doc(db(ME), path), data));
    }
  });

  it("another user is refused", async () => {
    await assertFails(setDoc(doc(db(OTHER), path), plan()));
    await assertSucceeds(setDoc(doc(db(ME), path), plan()));
    await assertFails(getDoc(doc(db(OTHER), path)));
  });
});

describe("users/{uid}/studySessions", () => {
  const path = `users/${ME}/studySessions/s1`;

  it("I can save a session, add focus minutes and notes, then finish it", async () => {
    await assertSucceeds(setDoc(doc(db(ME), path), session()));
    await assertSucceeds(updateDoc(doc(db(ME), path), {
      actualMinutes: 25, notes: "Solve 10 problems.", updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(db(ME), path), {
      status: "done", updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(deleteDoc(doc(db(ME), path)));
  });

  it("a session saved before notes existed is still valid", async () => {
    const old = session();
    delete (old as Record<string, unknown>).notes;
    await assertSucceeds(setDoc(doc(db(ME), path), old));
  });

  it("bad sessions are refused", async () => {
    const bad = [
      session({plannedMinutes: 9}),
      session({plannedMinutes: 181}),
      session({actualMinutes: -1}),
      session({status: "late"}),
      session({date: "01/12/2026"}),
      session({notes: "x".repeat(501)}),
      session({notes: 5}),
      session({topicId: ""}),
      session({extra: 1}),
    ];
    for (const data of bad) {
      await assertFails(setDoc(doc(db(ME), path), data));
    }
  });

  it("another user is refused", async () => {
    await assertFails(setDoc(doc(db(OTHER), path), session()));
  });

  it("createdAt cannot change", async () => {
    await assertSucceeds(setDoc(doc(db(ME), path), session()));
    await assertFails(updateDoc(doc(db(ME), path), {
      createdAt: Timestamp.fromMillis(0),
    }));
  });
});