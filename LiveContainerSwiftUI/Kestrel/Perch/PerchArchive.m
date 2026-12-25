//
//  PerchArchive.m
//  Kestrel OS — Perch tweak store
//

#import "PerchArchive.h"

#include <string.h>
#include <sys/stat.h>

#include "../../Utilities/archive.h"
#include "../../Utilities/archive_entry.h"

static NSString *const PerchErrorDomain = @"PerchArchive";

static const int64_t kMaxIndexBytes = 400LL * 1024 * 1024;
static const int64_t kMaxMemberBytes = 600LL * 1024 * 1024;
static const int64_t kMaxFileBytes = 300LL * 1024 * 1024;

static NSError *PerchError(NSString *message) {
    return [NSError errorWithDomain:PerchErrorDomain code:1
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

static NSString *ArchiveMessage(struct archive *a, NSString *fallback) {
    const char *s = archive_error_string(a);
    if (s && s[0]) {
        return [NSString stringWithFormat:@"%@ (%s)", fallback, s];
    }
    return fallback;
}

/// Reads the current entry's data fully into memory, up to `limit` bytes.
static NSData *ReadEntryData(struct archive *a, int64_t limit, NSString **failure) {
    NSMutableData *out = [NSMutableData data];
    char buffer[64 * 1024];
    for (;;) {
        la_ssize_t n = archive_read_data(a, buffer, sizeof(buffer));
        if (n == 0) break;
        if (n < 0) {
            *failure = ArchiveMessage(a, @"Couldn't read the archive");
            return nil;
        }
        if ((int64_t)out.length + n > limit) {
            *failure = @"The file is too large";
            return nil;
        }
        [out appendBytes:buffer length:(NSUInteger)n];
    }
    return out;
}

/// A path inside a package, cleaned: no leading "./" or "/", no empty or "."
/// parts, and nil when any part is "..".
static NSString *CleanMemberPath(const char *raw) {
    if (!raw) return nil;
    NSString *path = [NSString stringWithUTF8String:raw];
    if (!path) return nil;
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSString *part in [path componentsSeparatedByString:@"/"]) {
        if (part.length == 0 || [part isEqualToString:@"."]) continue;
        if ([part isEqualToString:@".."]) return nil;
        [parts addObject:part];
    }
    if (parts.count == 0) return nil;
    return [parts componentsJoinedByString:@"/"];
}

@implementation PerchArchive

+ (NSData *)decompressData:(NSData *)data error:(NSError **)error {
    struct archive *a = archive_read_new();
    archive_read_support_filter_all(a);
    archive_read_support_format_raw(a);
    if (archive_read_open_memory(a, data.bytes, data.length) != ARCHIVE_OK) {
        if (error) *error = PerchError(ArchiveMessage(a, @"Couldn't open the repo's package list"));
        archive_read_free(a);
        return nil;
    }
    struct archive_entry *entry = NULL;
    if (archive_read_next_header(a, &entry) != ARCHIVE_OK) {
        if (error) *error = PerchError(ArchiveMessage(a, @"Couldn't read the repo's package list"));
        archive_read_free(a);
        return nil;
    }
    NSString *failure = nil;
    NSData *out = ReadEntryData(a, kMaxIndexBytes, &failure);
    archive_read_free(a);
    if (!out) {
        if (error) *error = PerchError(failure ?: @"Couldn't unpack the repo's package list");
        return nil;
    }
    return out;
}

/// The control file's text from a control.tar.* member.
static NSString *ControlText(NSData *member) {
    struct archive *a = archive_read_new();
    archive_read_support_filter_all(a);
    archive_read_support_format_tar(a);
    archive_read_support_format_gnutar(a);
    NSString *result = nil;
    if (archive_read_open_memory(a, member.bytes, member.length) == ARCHIVE_OK) {
        struct archive_entry *entry = NULL;
        while (archive_read_next_header(a, &entry) == ARCHIVE_OK) {
            NSString *path = CleanMemberPath(archive_entry_pathname(entry));
            if ([path isEqualToString:@"control"] && archive_entry_filetype(entry) == AE_IFREG) {
                NSString *failure = nil;
                NSData *data = ReadEntryData(a, 1024 * 1024, &failure);
                if (data) {
                    result = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding]
                        ?: [[NSString alloc] initWithData:data encoding:NSISOLatin1StringEncoding];
                }
                break;
            }
            archive_read_data_skip(a);
        }
    }
    archive_read_free(a);
    return result;
}

/// Writes the regular files of a data.tar.* member into `folder`.
static BOOL UnpackData(NSData *member, NSString *folder, NSUInteger *count, NSString **failure) {
    struct archive *a = archive_read_new();
    archive_read_support_filter_all(a);
    archive_read_support_format_tar(a);
    archive_read_support_format_gnutar(a);
    if (archive_read_open_memory(a, member.bytes, member.length) != ARCHIVE_OK) {
        *failure = ArchiveMessage(a, @"Couldn't open the package's files");
        archive_read_free(a);
        return NO;
    }
    NSFileManager *fm = NSFileManager.defaultManager;
    struct archive_entry *entry = NULL;
    int r;
    while ((r = archive_read_next_header(a, &entry)) == ARCHIVE_OK) {
        if (archive_entry_filetype(entry) != AE_IFREG
            || archive_entry_hardlink(entry) != NULL
            || archive_entry_symlink(entry) != NULL) {
            archive_read_data_skip(a);
            continue;
        }
        NSString *path = CleanMemberPath(archive_entry_pathname(entry));
        if (!path) {
            archive_read_data_skip(a);
            continue;
        }
        if (archive_entry_size_is_set(entry) && archive_entry_size(entry) > kMaxFileBytes) {
            archive_read_data_skip(a);
            continue;
        }
        NSString *target = [folder stringByAppendingPathComponent:path];
        NSString *parent = target.stringByDeletingLastPathComponent;
        // Never write through something that isn't a plain folder.
        BOOL isDir = NO;
        if ([fm fileExistsAtPath:target isDirectory:&isDir] && isDir) {
            archive_read_data_skip(a);
            continue;
        }
        if (![fm createDirectoryAtPath:parent withIntermediateDirectories:YES attributes:nil error:nil]) {
            archive_read_data_skip(a);
            continue;
        }
        NSString *readFailure = nil;
        NSData *data = ReadEntryData(a, kMaxFileBytes, &readFailure);
        if (!data) {
            *failure = readFailure;
            archive_read_free(a);
            return NO;
        }
        [fm removeItemAtPath:target error:nil];
        if (![data writeToFile:target atomically:NO]) {
            *failure = [NSString stringWithFormat:@"Couldn't save %@", path.lastPathComponent];
            archive_read_free(a);
            return NO;
        }
        // Keep execute bits (an app's main binary needs them), owner can always read and write.
        chmod(target.fileSystemRepresentation, (archive_entry_perm(entry) & 0755) | 0644);
        (*count)++;
    }
    if (r != ARCHIVE_EOF) {
        *failure = ArchiveMessage(a, @"The package's files are damaged or use a format this iPad can't unpack");
        archive_read_free(a);
        return NO;
    }
    archive_read_free(a);
    return YES;
}

+ (NSString *)unpackDebAtPath:(NSString *)debPath toFolder:(NSString *)folder error:(NSError **)error {
    struct archive *a = archive_read_new();
    archive_read_support_filter_none(a);
    archive_read_support_format_ar(a);
    if (archive_read_open_filename(a, debPath.fileSystemRepresentation, 64 * 1024) != ARCHIVE_OK) {
        if (error) *error = PerchError(ArchiveMessage(a, @"This file isn't a .deb package"));
        archive_read_free(a);
        return nil;
    }
    NSString *control = nil;
    BOOL sawData = NO;
    NSUInteger count = 0;
    struct archive_entry *entry = NULL;
    while (archive_read_next_header(a, &entry) == ARCHIVE_OK) {
        const char *rawName = archive_entry_pathname(entry);
        NSString *name = rawName ? [NSString stringWithUTF8String:rawName] : @"";
        while ([name hasSuffix:@"/"]) name = [name substringToIndex:name.length - 1];
        if ([name hasPrefix:@"control.tar"]) {
            NSString *failure = nil;
            NSData *member = ReadEntryData(a, 16 * 1024 * 1024, &failure);
            if (member) control = ControlText(member);
        } else if ([name hasPrefix:@"data.tar"]) {
            NSString *failure = nil;
            NSData *member = ReadEntryData(a, kMaxMemberBytes, &failure);
            if (!member) {
                if (error) *error = PerchError(failure ?: @"Couldn't read the package's files");
                archive_read_free(a);
                return nil;
            }
            if (!UnpackData(member, folder, &count, &failure)) {
                if (error) *error = PerchError(failure ?: @"Couldn't unpack the package");
                archive_read_free(a);
                return nil;
            }
            sawData = YES;
        } else {
            archive_read_data_skip(a);
        }
    }
    archive_read_free(a);
    if (!sawData) {
        if (error) *error = PerchError(@"The package has no files in it");
        return nil;
    }
    return control ?: @"";
}

#pragma mark - Packing apps

+ (BOOL)packAppAtPath:(NSString *)appPath toIPA:(NSString *)ipaPath error:(NSError **)error {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *appName = appPath.lastPathComponent;
    [fm removeItemAtPath:ipaPath error:nil];
    struct archive *w = archive_write_new();
    archive_write_set_format_zip(w);
    if (archive_write_open_filename(w, ipaPath.fileSystemRepresentation) != ARCHIVE_OK) {
        if (error) *error = PerchError(ArchiveMessage(w, @"Couldn't make the app file"));
        archive_write_free(w);
        return NO;
    }
    NSMutableArray<NSString *> *items = [NSMutableArray arrayWithObject:@""];
    NSDirectoryEnumerator *walker = [fm enumeratorAtPath:appPath];
    for (NSString *relative in walker) {
        [items addObject:relative];
    }
    BOOL ok = YES;
    for (NSString *relative in items) {
        NSString *full = relative.length ? [appPath stringByAppendingPathComponent:relative] : appPath;
        NSDictionary *attrs = [fm attributesOfItemAtPath:full error:nil];
        if (!attrs) continue;
        NSString *type = attrs.fileType;
        BOOL isDir = [type isEqualToString:NSFileTypeDirectory];
        BOOL isFile = [type isEqualToString:NSFileTypeRegular];
        if (!isDir && !isFile) continue;
        NSString *inside = relative.length
            ? [NSString stringWithFormat:@"Payload/%@/%@", appName, relative]
            : [NSString stringWithFormat:@"Payload/%@", appName];
        if (isDir) inside = [inside stringByAppendingString:@"/"];
        struct archive_entry *entry = archive_entry_new();
        archive_entry_set_pathname(entry, inside.UTF8String);
        archive_entry_set_filetype(entry, isDir ? AE_IFDIR : AE_IFREG);
        archive_entry_set_perm(entry, isDir ? 0755 : (((mode_t)attrs.filePosixPermissions & 0755) | 0644));
        archive_entry_set_size(entry, isDir ? 0 : (la_int64_t)attrs.fileSize);
        if (archive_write_header(w, entry) != ARCHIVE_OK) {
            archive_entry_free(entry);
            ok = NO;
            break;
        }
        if (isFile) {
            NSInputStream *stream = [NSInputStream inputStreamWithFileAtPath:full];
            [stream open];
            uint8_t buffer[64 * 1024];
            NSInteger n;
            while ((n = [stream read:buffer maxLength:sizeof(buffer)]) > 0) {
                if (archive_write_data(w, buffer, (size_t)n) < 0) {
                    ok = NO;
                    break;
                }
            }
            [stream close];
        }
        archive_entry_free(entry);
        if (!ok) break;
    }
    if (!ok && error) *error = PerchError(ArchiveMessage(w, @"Couldn't make the app file"));
    archive_write_close(w);
    archive_write_free(w);
    if (!ok) [fm removeItemAtPath:ipaPath error:nil];
    return ok;
}

#pragma mark - Mach-O

#define PERCH_MH_MAGIC_64 0xfeedfacfu
#define PERCH_FAT_MAGIC 0xcafebabeu
#define PERCH_FAT_MAGIC_64 0xcafebabfu
#define PERCH_CPU_ARM64 0x0100000Cu
#define PERCH_SUBTYPE_ARM64E 2u

static uint32_t ReadLE32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static uint32_t ReadBE32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static uint64_t ReadBE64(const uint8_t *p) {
    return ((uint64_t)ReadBE32(p) << 32) | (uint64_t)ReadBE32(p + 4);
}

static NSDictionary<NSString *, NSString *> *SubstrateRewrites(void) {
    static NSDictionary *map;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *target = @"@rpath/CydiaSubstrate.framework/CydiaSubstrate";
        map = @{
            @"/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate": target,
            @"/var/jb/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate": target,
            @"/usr/lib/libsubstrate.dylib": target,
            @"/var/jb/usr/lib/libsubstrate.dylib": target,
            @"@rpath/libsubstrate.dylib": target,
        };
    });
    return map;
}

/// Walks one thin 64-bit slice. Returns NO when it isn't a usable Mach-O.
static BOOL ScanSlice(uint8_t *bytes, uint64_t sliceOffset, uint64_t sliceSize, uint64_t fileSize,
                      NSMutableOrderedSet<NSString *> *deps, NSMutableOrderedSet<NSString *> *patched,
                      uint32_t *cpuType, uint32_t *cpuSubtype) {
    if (sliceOffset + 32 > fileSize || sliceSize < 32) return NO;
    uint8_t *base = bytes + sliceOffset;
    if (ReadLE32(base) != PERCH_MH_MAGIC_64) return NO;
    *cpuType = ReadLE32(base + 4);
    *cpuSubtype = ReadLE32(base + 8) & 0x00ffffffu;
    uint32_t ncmds = ReadLE32(base + 16);
    uint32_t sizeofcmds = ReadLE32(base + 20);
    uint64_t limit = MIN(sliceSize, fileSize - sliceOffset);
    if (32 + (uint64_t)sizeofcmds > limit) return NO;
    uint64_t cursor = 32;
    NSDictionary *rewrites = SubstrateRewrites();
    for (uint32_t i = 0; i < ncmds; i++) {
        if (cursor + 8 > 32 + (uint64_t)sizeofcmds) break;
        uint32_t cmd = ReadLE32(base + cursor);
        uint32_t cmdsize = ReadLE32(base + cursor + 4);
        if (cmdsize < 8 || cursor + cmdsize > 32 + (uint64_t)sizeofcmds) break;
        uint32_t plain = cmd & ~0x80000000u;
        BOOL isDylib = (cmd == 0x0c /* LC_LOAD_DYLIB */) || (plain == 0x18 /* WEAK */)
            || (plain == 0x1f /* REEXPORT */) || (cmd == 0x20 /* LAZY */) || (plain == 0x23 /* UPWARD */);
        if (isDylib && cmdsize >= 24) {
            uint32_t nameOffset = ReadLE32(base + cursor + 8);
            if (nameOffset >= 24 && nameOffset < cmdsize) {
                char *name = (char *)(base + cursor + nameOffset);
                size_t room = cmdsize - nameOffset;
                size_t len = strnlen(name, room);
                NSString *dep = [[NSString alloc] initWithBytes:name length:len encoding:NSUTF8StringEncoding];
                if (dep) {
                    NSString *replacement = rewrites[dep];
                    if (replacement && replacement.length + 1 <= room) {
                        memset(name, 0, room);
                        memcpy(name, replacement.UTF8String, replacement.length);
                        [patched addObject:dep];
                        dep = replacement;
                    }
                    [deps addObject:dep];
                }
            }
        }
        cursor += cmdsize;
    }
    return YES;
}

+ (NSDictionary<NSString *, id> *)prepareMachOAtPath:(NSString *)path error:(NSError **)error {
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    if (!attrs || attrs.fileSize > (unsigned long long)kMaxFileBytes) {
        if (error) *error = PerchError(@"Couldn't read the tweak's library");
        return nil;
    }
    NSMutableData *data = [NSMutableData dataWithContentsOfFile:path];
    if (!data || data.length < 32) {
        return @{@"isMachO": @NO, @"arm64": @NO, @"arm64e": @NO, @"dependencies": @[], @"patched": @[]};
    }
    uint8_t *bytes = data.mutableBytes;
    uint64_t size = data.length;
    NSMutableOrderedSet *deps = [NSMutableOrderedSet orderedSet];
    NSMutableOrderedSet *patched = [NSMutableOrderedSet orderedSet];
    BOOL arm64 = NO, arm64e = NO, isMachO = NO;

    uint32_t magicBE = ReadBE32(bytes);
    if (magicBE == PERCH_FAT_MAGIC || magicBE == PERCH_FAT_MAGIC_64) {
        BOOL wide = (magicBE == PERCH_FAT_MAGIC_64);
        uint32_t count = ReadBE32(bytes + 4);
        uint64_t entrySize = wide ? 32 : 20;
        if (count > 0 && count < 32 && 8 + count * entrySize <= size) {
            for (uint32_t i = 0; i < count; i++) {
                uint8_t *e = bytes + 8 + i * entrySize;
                uint64_t offset = wide ? ReadBE64(e + 8) : ReadBE32(e + 8);
                uint64_t sliceSize = wide ? ReadBE64(e + 16) : ReadBE32(e + 12);
                uint32_t type = 0, subtype = 0;
                if (ScanSlice(bytes, offset, sliceSize, size, deps, patched, &type, &subtype)) {
                    isMachO = YES;
                    if (type == PERCH_CPU_ARM64) {
                        if (subtype == PERCH_SUBTYPE_ARM64E) arm64e = YES; else arm64 = YES;
                    }
                }
            }
        }
    } else if (ReadLE32(bytes) == PERCH_MH_MAGIC_64) {
        uint32_t type = 0, subtype = 0;
        if (ScanSlice(bytes, 0, size, size, deps, patched, &type, &subtype)) {
            isMachO = YES;
            if (type == PERCH_CPU_ARM64) {
                if (subtype == PERCH_SUBTYPE_ARM64E) arm64e = YES; else arm64 = YES;
            }
        }
    }

    if (patched.count > 0) {
        if (![data writeToFile:path atomically:YES]) {
            if (error) *error = PerchError(@"Couldn't update the tweak's library");
            return nil;
        }
    }
    return @{
        @"isMachO": @(isMachO),
        @"arm64": @(arm64),
        @"arm64e": @(arm64e),
        @"dependencies": deps.array,
        @"patched": patched.array,
    };
}

@end
