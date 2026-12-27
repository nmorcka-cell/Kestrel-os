//
//  KSRun.h
//  Kestrel OS
//
//  Keeps a small record of what is running, so that after a crash Kestrel OS
//  can say which app it was and how it ended. Only facts are kept here. What
//  they mean is worked out in Kestrel/Fix (Swift).
//

#import <Foundation/Foundation.h>
#include <signal.h>

NS_ASSUME_NONNULL_BEGIN

@interface KSRun : NSObject
/// Runs that ended without Kestrel OS asking for it, oldest first. Reading
/// them clears them.
+ (NSArray<NSDictionary<NSString *, id> *> *)takeEndedRuns;
/// The last app that ran inside Kestrel OS, however it ended.
+ (nullable NSDictionary<NSString *, id> *)lastApp;
/// What is on screen, like "Using Notes", for the record of this run.
+ (void)noteDoing:(NSString *)text;
/// Leaves a problem for the Troubleshooter from any process of Kestrel OS: a
/// running app, a tweak, the signer or a terminal. Keys: area, code and message, and
/// if known fix, app, appVersion, bundleID, doing (texts) and details (texts).
+ (void)reportProblem:(NSDictionary<NSString *, id> *)problem;
/// The problems left with `reportProblem:`, oldest first. Reading them clears them.
+ (NSArray<NSDictionary<NSString *, id> *> *)takeReportedProblems;
@end

/// Reads how the last run ended and starts the record of this one.
void KSRunStartProcess(void);
/// This process now turns into an app, named by its folder, or into the signer.
void KSRunBeginApp(NSString *_Nullable folder, BOOL isSigner);
/// Kestrel OS is about to end this process itself.
void KSRunLeaving(void);
void KSRunRecordException(NSException *exception);
/// Safe to call from a signal handler. `info` and `context` can be NULL.
void KSRunRecordSignal(int number, siginfo_t *_Nullable info, void *_Nullable context);

NS_ASSUME_NONNULL_END
