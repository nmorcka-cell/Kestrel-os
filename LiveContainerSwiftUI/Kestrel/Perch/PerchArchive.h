//
//  PerchArchive.h
//  Kestrel OS — Perch tweak store
//
//  Reads APT repo indexes and .deb packages with the system's libarchive,
//  and checks (and lightly patches) the tweak libraries inside them so they
//  can load in apps run by LiveContainer's TweakLoader.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface PerchArchive : NSObject

/// Decompresses a Packages index (gzip, xz, lzma, bzip2, or zstd where the
/// system's libarchive has it). Data that isn't compressed comes back as is.
+ (nullable NSData *)decompressData:(NSData *)data error:(NSError **)error;

/// Unpacks a .deb: every regular file in its data archive goes into
/// `folder` (paths that could leave the folder, links and devices are
/// skipped). Returns the text of the package's control file, or an empty
/// string when it has none.
+ (nullable NSString *)unpackDebAtPath:(NSString *)debPath
                              toFolder:(NSString *)folder
                                 error:(NSError **)error;

/// Looks at a Mach-O library. Keys in the result:
/// "isMachO" (bool), "arm64" (bool, a plain arm64 slice), "arm64e" (bool),
/// "dependencies" (array of strings), "patched" (array of strings: the
/// jailbreak Substrate paths it now loads from the app's own copy instead).
/// The file is rewritten only when something was patched.
+ (nullable NSDictionary<NSString *, id> *)prepareMachOAtPath:(NSString *)path
                                                        error:(NSError **)error;

/// Packs an unpacked .app bundle into an .ipa (Payload/<App>.app) at
/// `ipaPath`, so zContainer's installer can add it like any other app.
+ (BOOL)packAppAtPath:(NSString *)appPath
                toIPA:(NSString *)ipaPath
                error:(NSError **)error;

/// Whether the app's main program inside an .ipa is still encrypted by the
/// App Store, read without unpacking the .ipa. Nil when it can't tell.
+ (nullable NSNumber *)encryptionStateOfExecutable:(NSString *)executable
                                             inIPA:(NSString *)ipaPath;

@end

NS_ASSUME_NONNULL_END
