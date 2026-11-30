// AppStrings = every text the user can see, in ONE place.
// Never write user-facing text inside a screen. Add it here instead, in the
// section of your feature, so translation can be added later.
//
// Usage:
//   Text(AppStrings.habitsTitle)
//   Text(AppStrings.habitsProgress(2, 5))
//
// Each owner edits only their own section. Add a new section for your feature
// if it is not here yet.

class AppStrings {
  const AppStrings._();

  // ===== Common (M1) =====

  // ===== Auth (M1) =====
  static const String onboardingSkip = 'Skip';
  static const String onboardingNext = 'Next';
  static const String onboardingGetStarted = 'Get started';
  static const String onboardingHaveAccount = 'I already have an account';
  static const String onboardingTitle1 = 'Plan your studies with AI';
  static const String onboardingSubtitle1 =
      'Tell us your subjects and exam dates. Baseet builds your study plan for you.';
  static const String onboardingTitle2 = 'Build habits, stay focused';
  static const String onboardingSubtitle2 =
      'Track daily habits and use the focus timer to get more done.';
  static const String onboardingTitle3 = 'See your week clearly';
  static const String onboardingSubtitle3 =
      'Weekly reports show your progress and give you tips to improve.';

  // Shared form fields.
  static const String authNameLabel = 'Full name';
  static const String authNameHint = 'Your name';
  static const String authEmailLabel = 'Email';
  static const String authEmailHint = 'name@example.com';
  static const String authPasswordLabel = 'Password';
  static const String authPasswordHint = 'Your password';
  static const String authNewPasswordHint = 'At least 8 characters';
  static const String authConfirmPasswordLabel = 'Confirm password';
  static const String authConfirmPasswordHint = 'Type your password again';
  static const String authOr = 'or';
  static const String authContinueWithGoogle = 'Continue with Google';

  // Password strength (under the password on Register).
  static const String passwordRule = 'At least 8 characters';
  static const String passwordWeak = 'Weak';
  static const String passwordMedium = 'Medium';
  static const String passwordStrong = 'Strong';
  static const String passwordTooWeak =
      'Too weak. Mix letters with numbers or symbols.';

  // Login.
  static const String loginTitle = 'Welcome back';
  static const String loginSubtitle = 'Log in to continue your plan';
  static const String loginAction = 'Log in';
  static const String loginForgotPassword = 'Forgot password?';
  static const String loginNoAccount = "Don't have an account?";
  static const String loginSignUpLink = 'Sign up';

  // Register.
  static const String registerTitle = 'Create your account';
  static const String registerSubtitle = 'Start planning smarter today';
  static const String registerAction = 'Create account';
  static const String registerHaveAccount = 'Already have an account?';
  static const String registerLoginLink = 'Log in';
  static const String registerAgreePrefix = 'I agree to the ';
  static const String registerTerms = 'Terms';
  static const String registerAgreeMiddle = ' and ';
  static const String registerPrivacy = 'Privacy Policy';
  static const String registerTermsRequired =
      'Please accept the Terms and Privacy Policy';

  // Forgot password.
  static const String forgotTitle = 'Forgot your password?';
  static const String forgotSubtitle =
      "Enter your email and we'll send you a link to reset it.";
  static const String forgotAction = 'Send reset link';
  static const String forgotBackToLogin = 'Back to log in';

  /// "Check your inbox. We sent a link to x@y.com"
  static String forgotSent(String email) =>
      'Check your inbox. We sent a link to $email';

  // ===== Profile and Settings (M1) =====
  static const String profileTitle = 'Profile';
  static const String profileEdit = 'Edit profile';
  static const String profileEditTitle = 'Edit profile';
  static const String profileSave = 'Save';
  static const String profileNameSaved = 'Your name was updated.';
  static const String profileStreak = 'day streak';
  static const String profileStudied = 'studied';
  static const String profileTasksDone = 'tasks done';
  static const String profileWeeklyAnalytics = 'Weekly analytics';
  static const String profileWeeklyReport = 'Weekly AI report';
  static const String profileStudyPreferences = 'Study preferences';
  static const String profileSettings = 'Settings';
  static const String profileComingSoon = 'Coming soon.';
  static const String profileChangeAvatar = 'Change avatar';
  static const String profileChooseAvatar = 'Choose your avatar';
  static const String profileUseInitial = 'Use my initial';
  static const String profileAvatarSaved = 'Your avatar was updated.';

  static const String settingsTitle = 'Settings';
  static const String settingsStudySection = 'Study preferences';
  static const String settingsDailyHours = 'Daily study hours';
  static const String settingsStudyTime = 'Preferred study time';
  static const String settingsWeekStart = 'Week starts on';
  static const String settingsTimezone = 'Time zone';
  static const String settingsAppearanceSection = 'Appearance';
  static const String settingsTheme = 'Theme';
  static const String settingsThemeLight = 'Light';
  static const String settingsThemeDark = 'Dark';
  static const String settingsThemeSystem = 'System';
  static const String settingsAiSection = 'AI';
  static const String settingsAiSwitch = 'Use AI features';
  static const String settingsAiNote =
      'AI can make mistakes. You can turn it off any time.';
  static const String settingsAccountSection = 'Account';
  static const String settingsSignOut = 'Sign out';
  static const String settingsDeleteAccount = 'Delete account';

  static const String studyTimeMorning = 'Morning';
  static const String studyTimeAfternoon = 'Afternoon';
  static const String studyTimeEvening = 'Evening';
  static const String studyTimeNight = 'Night';

  static const String deleteTitle = 'Delete your account?';
  static const String deleteMessage =
      "This deletes your tasks, study plans, habits and focus history. "
      "This can't be undone.";
  static const String deleteConfirmWord = 'DELETE';
  static const String deleteHint = 'Type DELETE to confirm';
  static const String deleteCancel = 'Cancel';
  static const String deleteAction = 'Delete account';
  static const String deletePasswordHint = 'Your password';
  static const String deletePasswordHelper =
      'For your security. Signed in with Google? Leave it empty.';
  static const String deleteShowPassword = 'Show password';
  static const String deleteHidePassword = 'Hide password';

  // ===== Home (M3) =====

  // ===== Tasks (M3) =====

  // ===== Study planner (M2) =====

  // Subjects list
  static const String studySubjectsTitle = 'Subjects';
  static const String studyAddSubject = 'Add subject';
  static const String studySubjectsEmptyTitle = 'No subjects yet';
  static const String studySubjectsEmptyMessage =
      'Add your first subject to start planning your studies.';
  static const String studyAddFirstSubject = 'Add your first subject';
  static const String studySubjectSaved = 'Subject saved';
  static const String studyMore = 'More';
  static const String studyEdit = 'Edit';
  static const String studyDelete = 'Delete';
  static String studyDeleted(String name) => '"$name" deleted';
  static String studyDeleteSubjectTitle(String name) => 'Delete "$name"?';
  static String studyDeleteSubjectMessage(int topics) => topics == 0
      ? 'Its planned sessions will be deleted too.'
      : 'Its $topics ${topics == 1 ? 'topic' : 'topics'} and planned '
            'sessions will be deleted too.';
  static String studyTopicsProgress(int done, int total) =>
      '$done of $total topics';
  static String studyExamOver(String date) => 'Exam is over · $date';
  static const String studyExamToday = 'Exam today';
  static String studyExamTomorrow(String date) => 'Exam tomorrow · $date';
  static String studyExamInDays(int days, String date) =>
      'Exam in $days days · $date';
  static String studyExamOn(String date) => 'Exam $date';

  // Subject form
  static const String studyNewSubject = 'New subject';
  static const String studyEditSubject = 'Edit subject';
  static const String studySubjectNotFound = 'Subject not found';
  static const String studyMaybeDeleted = 'It may have been deleted.';
  static const String studyBack = 'Back';
  static const String studySubjectNameLabel = 'Subject name';
  static const String studySubjectNameHint = 'e.g. Physics';
  static const String studyColorLabel = 'Color';
  static const String studyExamDateLabel = 'Exam date';
  static const String studyPriorityLabel = 'Priority';
  static const String studySubjectFormTip =
      'Add topics after saving, then generate your study plan.';
  static const String studySaveChanges = 'Save changes';
  static const String studySaveSubject = 'Save subject';
  static const String studySubjectNameRequired = 'Enter a subject name';
  static String studyNameTooLong(int max) => 'Use $max characters or fewer';
  static const String studyExamDateRequired = 'Pick the exam date';
  static const String studyExamDateInPast =
      'The exam date cannot be in the past';

  // Subject page
  static const String studySubjectTitle = 'Subject';
  static const String studyDeleteSubject = 'Delete subject';
  static const String studyGeneratePlan = 'Generate study plan';
  static const String studyBackToSubjects = 'Back to subjects';
  static const String studyTopicsTitle = 'Topics';
  static const String studyAddTopic = 'Add topic';
  static const String studyNoTopics =
      'No topics yet. Add the chapters or lessons you need to study, then '
      'generate a plan.';
  static const String studyTopicSaved = 'Topic saved';
  static String studyDeleteTopicTitle(String title) => 'Delete "$title"?';
  static const String studyDeleteTopicMessage =
      'Its planned sessions will be deleted too.';
  static String studyTopicsDone(int done, int total) =>
      '$done of $total topics done';
  static String studyPercentDone(int percent) => '$percent percent done';
  static String studyExamWasOn(String date) => 'Exam was on $date';
  static String studyExamTodayOn(String date) => 'Exam today · $date';
  static String studyExamOnTomorrow(String date) => 'Exam on $date · tomorrow';
  static String studyExamOnInDays(String date, int days) =>
      'Exam on $date · in $days days';

  // Topics
  static const String studyNewTopic = 'New topic';
  static const String studyEditTopic = 'Edit topic';
  static const String studyTopicNotFound = 'Topic not found';
  static const String studyTopicTitleLabel = 'Topic title';
  static const String studyTopicTitleHint = "e.g. Newton's laws";
  static const String studyDifficultyLabel = 'Difficulty';
  static const String studyDifficultyHelper = '1 = easy, 5 = hard';
  static String studyDifficultyOf(int level, int max) =>
      'Difficulty $level of $max';
  static const String studyEstimatedHoursLabel = 'Estimated hours';
  static const String studyEstimatedHoursHint = 'e.g. 1.5';
  static const String studyHoursRange = 'Between 0.5 and 200 hours.';
  static const String studyStatusLabel = 'Status';
  static const String studySaveTopic = 'Save topic';
  static const String studyDeleteTopic = 'Delete topic';
  static const String studyTopicOptions = 'Topic options';
  static String studyEstimated(String duration) => 'Est. $duration';
  static const String studyTopicDone = 'Done';
  static const String studyTopicInProgress = 'In progress';
  static const String studyTopicNotStarted = 'Not started';
  static const String studyTopicTitleRequired = 'Enter a topic title';
  static const String studyDifficultyRequired = 'Pick a difficulty';
  static const String studyHoursRequired = 'Enter the estimated hours';
  static const String studyHoursNotNumber = 'Enter a number, e.g. 1.5';
  static const String studyHoursOutOfRange = 'Use between 0.5 and 200 hours';

  // Durations: "45 min", "1 h", "1.5 h", "2 h 20 min"
  static String studyMinutes(int minutes) => '$minutes min';
  static String studyHours(String hours) => '$hours h';
  static String studyHoursMinutes(int hours, int minutes) =>
      '$hours h $minutes min';
  static String studyMinutesOf(int done, int planned) =>
      '$done of $planned min';

  // Weekly plan
  static const String studyPlanTitle = 'Study plan';
  static const String studyNewPlan = 'New plan';
  static const String studyNewPlanConfirmTitle = 'Make a new plan?';
  static const String studyNewPlanConfirmMessage =
      'When you save the new plan it replaces this one. Finished sessions '
      'stay in your history.';
  static const String studyContinue = 'Continue';
  static const String studyNoPlanTitle = 'No study plan yet';
  static const String studyNoPlanMessage =
      "Pick your subjects and we'll build a plan around your exams.";
  static const String studyCreatePlan = 'Create my plan';
  static String studyDayNoSessions(String day) => '$day · No sessions';
  static String studyDaySummary(String day, int sessions, String duration) =>
      '$day · $sessions ${sessions == 1 ? 'session' : 'sessions'} · '
      '$duration';
  static const String studyNothingPlanned = 'Nothing planned for this day.';
  static const String studyUnknownSubject = 'Subject';
  static const String studyUnknownTopic = 'Topic';
  static const String studyAdjustPlan = 'Adjust plan';
  static const String studyPreviousWeek = 'Previous week';
  static const String studyNextWeek = 'Next week';
  static const String studyStartFocus = 'Start focus session';
  static const String studySessionPlanned = 'Planned';
  static const String studySessionDone = 'Done';
  static const String studySessionSkipped = 'Skipped';
  static const String studySessionMissed = 'Missed';

  // Reschedule and notes sheets
  static const String studyReschedule = 'Reschedule';
  static const String studyDayLabel = 'Day';
  static const String studyStartTime = 'Start time';
  static const String studyMoveSession = 'Move session';
  static const String studyNotes = 'Notes';
  static const String studyNotesHint =
      'What will you cover? What should you remember?';
  static const String studySaveNotes = 'Save notes';
  static String studyNotesTooLong(int max) =>
      'Notes can be at most $max characters.';

  // Session details
  static const String studySessionTitle = 'Study session';
  static const String studySessionNotFound = 'Session not found';
  static const String studySessionRemoved =
      'This session was removed from your plan.';
  static const String studyBackToPlan = 'Back to my plan';
  static String studyCannotMove(String problem) =>
      "Can't move it there: ${problem.toLowerCase()}.";
  static const String studySkipConfirmTitle = 'Skip this session?';
  static const String studySkipConfirmMessage =
      'You can still move it to another time later.';
  static const String studySkip = 'Skip';
  static const String studySkipSession = 'Skip session';
  static String studyToday(String day) => 'Today · $day';
  static String studyPlannedMinutes(int minutes) => 'Planned: $minutes min';
  static String studyStudied(String duration) => 'Studied: $duration';
  static const String studyFinish = 'Finish';
  static String studyFinishHint(int toFinish, int planned) =>
      'Finish opens after $toFinish min of focus. The session is done by '
      'itself at $planned min.';
  static const String studyEditNotes = 'Edit notes';
  static const String studyNotesEmpty = 'Add what to cover or remember.';

  // Plan wizard
  static const String studyNewPlanTitle = 'New study plan';
  static const String studyPlanSaved = 'Study plan saved';
  static const String studyNothingToPlanTitle = 'Nothing to plan yet';
  static const String studyNothingToPlanMessage =
      'Add a subject with an exam from tomorrow on, and the topics you still '
      'need to study.';
  static String studyStepOf(int step, int steps) => 'Step $step of $steps';
  static const String studyChooseWhatToStudy = 'Choose what to study';
  static String studyExamLabel(String date) => 'Exam $date';
  static const String studyAllTopics = 'All topics';
  static String studyTopicSubtitle(String status, String duration) =>
      '$status · Est. $duration';
  static const String studySetYourTime = 'Set your time';
  static const String studyGenerate = 'Generate plan';
  static const String studyExamDates = 'Exam dates';
  static const String studyHoursPerDay = 'Hours per day';
  static const String studyNeedStudyTime =
      'Give at least one day some study time.';
  static const String studySessionLength = 'Session length';
  static const String studyAiNote =
      'Your plan is generated by AI. You can edit it before saving.';
  static const String studyDayOff = 'Day off';
  static String studyTimeOn(String day) => 'Study time on $day';
  static String studyShortHours(String hours) => '${hours}h';

  /// Monday first, like DateTime.weekday (1 = Monday).
  static const List<String> studyWeekdaysShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  // Repository checks
  static const String studySessionsWrongPlan =
      'Every session must belong to the plan being saved.';
  static const String studySessionsWrongAdjustedPlan =
      'Every session must belong to the plan being adjusted.';
  static const String studyMinutesMustBePositive =
      'Minutes must be greater than zero.';

  // Plan preview
  static const String studyYourPlan = 'Your plan';
  static const String studyYourAdjustedPlan = 'Your adjusted plan';
  static const String studyLeaveTitle = 'Leave without saving?';
  static const String studyLeaveMessage =
      "This plan is not saved yet. Making a new one uses another of today's "
      'AI plans.';
  static const String studyLeave = 'Leave';
  static const String studyStay = 'Stay';
  static const String studyRegenerateMessage =
      'The AI makes a new plan with the same choices. Your changes to this '
      'one are lost.';
  static const String studyKeep = 'Keep';
  static const String studyNoSessionsLeftTitle = 'No sessions left';
  static const String studyNoSessionsLeftMessage =
      'Regenerate to get a new plan, or go back to change your choices.';
  static String studySessionCount(int count) =>
      '$count ${count == 1 ? 'session' : 'sessions'}';
  static const String studyFixToSave =
      'Fix the marked sessions to save the plan.';
  static const String studyRegenerate = 'Regenerate';
  static const String studySavePlan = 'Save plan';
  static const String studyEditSession = 'Edit session';
  static const String studyRemoveSession = 'Remove session';
  static const String studyLength = 'Length';
  static const String studyDone = 'Done';

  // Plan problems (PlanValidator)
  static const String studyProblemInPast = 'This time has already passed';
  static const String studyProblemOverlap = 'Overlaps another session';
  static const String studyProblemDailyLimit =
      'More than your hours for this day';
  static const String studyProblemDuration =
      'A session must be 10 to 180 minutes';
  static const String studyProblemMaxSession =
      'Longer than your session length';
  static const String studyProblemExamDay = 'On or after the exam day';
  static const String studyProblemDayOff = 'This is one of your days off';
  static const String studyProblemOutsidePlan = 'Outside the plan dates';
  static const String studyProblemUnknown = 'Unknown subject or topic';

  // Adjust plan
  static const String studyAdjustTitle = 'Adjust your plan';
  static const String studyPlanUpdated = 'Plan updated';
  static const String studyAdjustNoPlanMessage =
      'Make a plan first, then you can adjust it.';
  static const String studyNothingToAdjustTitle = 'Nothing left to adjust';
  static const String studyNothingToAdjustMessage =
      'Every topic in this plan is done, or its exams are over.';
  static const String studySpreadMissed =
      'Spread missed sessions over the next days';
  static const String studyChangeHours = 'Change my available hours';
  static String studyAvailableFrom(String day) => 'Available from: $day';
  static const String studyUpdateRemaining = 'Update remaining sessions';
  static const String studyCancel = 'Cancel';
  static String studyMissedSessions(int count) =>
      'You missed $count ${count == 1 ? 'session' : 'sessions'}.';
  static const String studyOnTrack = "You're on track.";
  static String studyStudyLeft(String duration) => '$duration of study left.';

  // ===== Habits (M4) =====
  static const String habitsTitle = 'Habits';
  static const String habitsEmptyTitle = 'Start your first habit';
  static const String habitsEmptyMessage =
      'Small daily habits add up. Pick one to begin.';
  static const String habitsAddAction = 'Add habit';
  static const String habitsNothingDueTitle = 'Nothing due today';
  static const String habitsNothingDueMessage = 'Enjoy your day off.';
  static const String habitNewTitle = 'New habit';
  static const String habitEditTitle = 'Edit habit';
  static const String habitNameLabel = 'Name';
  static const String habitSaveAction = 'Save';
  static const String habitArchiveAction = 'Archive';
  static const String habitDeleteAction = 'Delete';
  static const String habitArchiveConfirmTitle = 'Archive habit?';
  static const String habitArchiveConfirmMessage =
      'It will stop showing in your daily list. Your history is kept.';
  static const String habitDeleteConfirmTitle = 'Delete habit?';
  static const String habitDeleteConfirmMessage =
      'The habit and its history will be removed. This cannot be undone.';

  // Form validation messages.
  static const String habitNameTaken =
      'You already have an active habit with this name.';
  static const String habitWeekdaysRequired = 'Choose at least one day.';
  static const String habitTimesPerWeekRange = 'Choose a number from 1 to 7.';

  static String habitsProgress(int done, int total) => '$done of $total done';

  static String habitStreakDays(int days) => days == 1 ? '1 day' : '$days days';

  static const String habitsEmptyCta = 'New habit';
  static const String habitsDoneToday = 'done today';
  static const String habitsAllDone = 'All done for today!';
  static const String habitsFocusTooltip = 'Focus timer';
  static const String habitsAddTooltip = 'Add habit';
  static const String habitMarkDone = 'Mark as done';
  static const String habitMarkUndone = 'Mark as not done';
  static const String habitTemplateRead = 'Read 10 pages';
  static const String habitTemplateWater = 'Drink water';
  static const String habitTemplateWalk = 'Walk 15 min';

  static String habitsKeepGoing(String? name) =>
      name == null ? 'Keep going!' : 'Keep going, $name!';

  static String habitStreakLabel(int days) => '$days-day streak';

  static const String habitsAiTitle = 'AI suggestions';
  static const String habitsAiGet = 'Get suggestions';
  static const String habitsAiAdd = 'Add';
  static const String habitsAiDismiss = 'Dismiss';
  static const String habitsAiRetry = 'Try again';
  static const String habitsAiUnavailable =
      'Suggestions are unavailable right now.';
  static const String habitsAiEmpty = 'No new suggestions for now.';
  static const String habitsAiDisclaimer = 'AI can make mistakes.';

  static const String habitSaveHabit = 'Save habit';
  static const String habitFormClose = 'Close';
  static const String habitFormIconLabel = 'Icon';
  static const String habitFormColorLabel = 'Color';
  static const String habitFormFrequencyLabel = 'Frequency';
  static const String habitFormStartDate = 'Start date';
  static const String habitFormSaved = 'Habit saved';
  static const String habitFormDecrease = 'Decrease';
  static const String habitFormIncrease = 'Increase';
  static const String habitFrequencyDaily = 'Daily';
  static const String habitFrequencyWeekdays = 'Weekdays';
  static const String habitFrequencyTimesPerWeek = 'Times per week';

  static String habitFormTimesPerWeekValue(int times) =>
      times == 1 ? '1 time per week' : '$times times per week';

  static String habitWeekdayLetter(int weekday) =>
      const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][weekday - 1];

  static String habitWeekdayName(int weekday) => const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ][weekday - 1];
  static const String habitDetailCurrentStreak = 'Current streak';
  static const String habitDetailBestStreak = 'Best streak';
  static const String habitDetailLast30Days = 'Last 30 days';
  static const String habitDetailLast7Days = 'Last 7 days';
  static const String habitDetailCompletion = 'Completion';
  static const String habitDetailEditTooltip = 'Edit habit';
  static const String habitDetailPrevMonth = 'Previous month';
  static const String habitDetailNextMonth = 'Next month';
  static const String habitDetailArchivedBadge = 'Archived';
  static const String habitEveryDay = 'Every day';

  static String habitEveryWeekdays(String days) => 'Every $days';

  static String habitTimesPerWeekSubtitle(int times) =>
      times == 1 ? 'Once a week' : '$times times a week';

  static String habitWeekdayShort(int weekday) =>
      const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][weekday - 1];

  static String habitDeleteConfirmWithStreak(int days) =>
      'Your $days-day streak and history will be lost. You can archive it instead.';

  static String habitDetailCompletionDays(int done, int due) => '$done/$due';

  static String habitDetailPercent(double rate) => '${(rate * 100).round()}%';
  // ===== Focus (M4) =====
  static const String focusTitle = 'Focus';
  static const String focusModeFocus = 'Focus';
  static const String focusModeShortBreak = 'Short break';
  static const String focusModeLongBreak = 'Long break';
  static const String focusStartAction = 'Start';
  static const String focusPauseAction = 'Pause';
  static const String focusResumeAction = 'Resume';
  static const String focusStopAction = 'Stop';
  static const String focusSkipBreakAction = 'Skip break';
  static const String focusSettingsTitle = 'Focus settings';
  static const String focusSettingsTimerSection = 'Timer';
  static const String focusSettingsBehaviourSection = 'Behaviour';
  static const String focusLabelFocus = 'Focus';
  static const String focusLabelShortBreak = 'Short break';
  static const String focusLabelLongBreak = 'Long break';
  static const String focusLabelSessionsBeforeLong =
      'Sessions before long break';
  static const String focusAutoStart = 'Auto-start next session';
  static const String focusSound = 'Sound';
  static const String focusVibration = 'Vibration';
  static const String focusKeepScreenOn = 'Keep screen on';
  static const String focusResetDefaults = 'Reset to defaults';
  static const String focusDecrease = 'Decrease';
  static const String focusIncrease = 'Increase';

  static String focusMinutesValue(int minutes) => '$minutes min';
  static const String focusStatsTooltip = 'Statistics';
  static const String focusSettingsTooltip = 'Settings';
  static const String focusLinkedTask = 'Linked to a task';
  static const String focusLinkedStudySession = 'Linked to a study session';
  static const String focusFocusDone = 'Focus block finished';
  static const String focusBreakDone = 'Break is over';
  static const String focusStartShortBreak = 'Start short break';
  static const String focusStartLongBreak = 'Start long break';

  static String focusCycleLabel(int done, int total) =>
      '$done of $total focus blocks done';

  static const String focusStatsTitle = 'Focus stats';
  static const String focusStatsToday = 'Today';
  static const String focusStatsYesterday = 'Yesterday';
  static const String focusStatsThisWeek = 'This week';
  static const String focusStatsStreak = 'Focus-day streak';
  static const String focusStatsLast7Days = 'Last 7 days';
  static const String focusStatsBestTime = 'Best time of day';
  static const String focusStatsTotalSessions = 'Total sessions';
  static const String focusStatsHistory = 'History';
  static const String focusStatsEmptyTitle = 'No focus sessions yet';
  static const String focusStatsEmptyMessage =
      'Start a session to see your stats here.';
  static const String focusStatsStartFocus = 'Start focus';
  static const String focusDayPartMorning = 'Morning (5 AM–12 PM)';
  static const String focusDayPartAfternoon = 'Afternoon (12–6 PM)';
  static const String focusDayPartEvening = 'Evening (6–9 PM)';
  static const String focusDayPartNight = 'Night (9 PM–5 AM)';

  static String focusHoursValue(String hours) => '$hours h';

  static String focusHistoryItem(String day, String time, int minutes) =>
      '$day $time · $minutes min';
  // ===== Analytics and AI (M5) =====
  static const brainlyAi = 'Baseet AI';
  static const aiDisclaimer = 'AI can make mistakes.';
  static const aiTyping = 'Baseet AI is typing';
  static const aiIntro =
      'Ask for help with studying, planning or productivity.';
  static const clearConversation = 'Clear conversation';
  static const clearConversationPrompt =
      'Delete the saved messages in this conversation?';
  static const messageHint = 'Message Baseet AI';
  static const messageLength =
      'Enter a message between 1 and 1,000 characters.';
  static const copyMessage = 'Copy message';
  static const copiedMessage = 'Message copied';
  static const confirm = 'Confirm';
  static const cancel = 'Cancel';
  static const retry = 'Retry';
  static const send = 'Send';
  static const actionDone = 'Added successfully';
  static const actionUnavailable =
      'This feature is unavailable in the preview.';
  static const suggestSchedule = 'Help me plan a study session';
  static const suggestPriorities = 'How can I prioritize my tasks?';
  static const suggestFocus = 'Help me get back on track';
  static const dailyTip = 'Daily tip';
  static const analytics = 'Weekly analytics';
  static const noAnalytics = 'Not enough data this week';
  static const previousWeek = 'Previous week';
  static const nextWeek = 'Next week';
  static const productivityScore = 'Productivity score';
  static const scoreFormula =
      'Tasks 35%, study 25%, habits 20%, focus 20%. '
      'The score averages each available completion rate using these weights. '
      'Weights are redistributed proportionally when an activity has no data.';
  static const weeklyReport = 'Weekly AI report';
  static const generateReport = 'Generate report';
  static const reportAfterWeek = 'Available after this week ends.';
  static const tasks = 'Tasks';
  static const study = 'Study';
  static const habits = 'Habits';
  static const focus = 'Focus';
  static const created = 'Created';
  static const completed = 'Completed';
  static const overdue = 'Overdue';
  static const planned = 'Planned';
  static const actual = 'Actual';
  static const minutes = 'min';
  static const sessions = 'sessions';
  static const noScore = 'No score yet';
  static const noComparison = 'Previous-week comparison unavailable';
  static const scoreChange = 'points vs. previous week';
  static const bestHabit = 'Best habit';

  // Baseet AI chat (new design)
  static const chatNewChat = 'New chat';
  static const chatHello = "Hi! I'm Baseet AI";
  static const chatHelloSubtitle =
      'I know your subjects, exams and plan. Ask me anything.';
  static const chatSuggestToday = 'What do I study today?';
  static const chatSuggestExam = 'When is my next exam?';
  static const chatSuggestPriorities = 'Help me prioritize my tasks';
  static const chatSuggestMotivate = 'Motivate me';
  static const chatQuickPlanDay = 'Plan my day';
  static const chatQuickExplain = 'Explain a topic';
  static const chatQuickMotivate = 'Motivate me';
  static const chatQuickQuiz = 'Quiz me';
  static const chatHint = 'Ask Baseet AI…';
  static const chatThinking = 'Baseet AI is thinking…';
  static const chatBusyTitle = 'Baseet AI is busy right now';
  static const chatErrorTitle = 'Something went wrong';
  static const chatTryAgain = 'Try again';
  static String chatLimitTitle(int limit) =>
      "You've reached today's AI limit ($limit messages).";
  static const chatLimitSubtitle = 'Come back tomorrow.';
  static const chatLimitHint = 'Daily limit reached';
  static const chatToday = 'Today';
  static const chatYesterday = 'Yesterday';
}
