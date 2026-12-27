//
//  KCodeColors.swift
//  Kestrel OS
//
//  Colors code by language: comments, strings, numbers and keywords. It is a
//  quick reader and not a full parser, so it can miss odd cases.
//
import UIKit

struct KCodeLanguage: Identifiable, Hashable {
    let id: String
    let name: String
    let extensions: [String]
    let keywords: String
    var lineComment: String? = nil
    var blockComment: (String, String)? = nil
    var quotes = "\"'"
    /// How to run a file in Linux: $f is the file, $b its name without the ending.
    var run: String? = nil
    /// The program that has to be there, and the Alpine package that brings it.
    var needs: (String, String)? = nil

    static func == (a: Self, b: Self) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }

    static let plain = KCodeLanguage(id: "plain", name: "Plain Text", extensions: ["txt", "log", "csv"], keywords: "", quotes: "")

    static let all: [KCodeLanguage] = [
        plain,
        KCodeLanguage(id: "python", name: "Python", extensions: ["py", "pyw"],
                      keywords: "False None True and as assert async await break class continue def del elif else except finally for from global if import in is lambda match case nonlocal not or pass raise return self try while with yield print len range str int float list dict set",
                      lineComment: "#", run: "python3 \"$f\"", needs: ("python3", "python3")),
        KCodeLanguage(id: "shell", name: "Shell", extensions: ["sh", "bash", "zsh", "profile"],
                      keywords: "if then else elif fi for while until do done case esac in function return exit export local read echo printf cd set unset shift test source alias trap",
                      lineComment: "#", run: "sh \"$f\"", needs: ("sh", "busybox")),
        KCodeLanguage(id: "js", name: "JavaScript", extensions: ["js", "mjs", "cjs", "ts", "jsx", "tsx"],
                      keywords: "async await break case catch class const continue debugger default delete do else export extends false finally for from function if import in instanceof let new null of return static super switch this throw true try typeof undefined var void while yield interface type enum implements readonly console",
                      lineComment: "//", blockComment: ("/*", "*/"), quotes: "\"'`", run: "node \"$f\"", needs: ("node", "nodejs")),
        KCodeLanguage(id: "swift", name: "Swift", extensions: ["swift"],
                      keywords: "actor any as associatedtype async await break case catch class continue default defer deinit do else enum extension fallthrough false fileprivate final for func guard if import in init inout internal is let mutating nil nonisolated open operator override private protocol public repeat rethrows return self Self some static struct subscript super switch throw throws true try typealias unowned var weak where while",
                      lineComment: "//", blockComment: ("/*", "*/"), quotes: "\""),
        KCodeLanguage(id: "c", name: "C and C++", extensions: ["c", "h", "cpp", "cc", "hpp", "m", "mm"],
                      keywords: "auto bool break case catch char class const constexpr continue default delete do double else enum extern false float for goto if inline int long namespace new nullptr operator private protected public register return short signed sizeof static struct switch template this throw true try typedef typename union unsigned using virtual void volatile while NULL include define ifdef ifndef endif pragma",
                      lineComment: "//", blockComment: ("/*", "*/"),
                      run: "case \"$f\" in *.c) cc=gcc;; *) cc=g++;; esac; $cc -O1 -o \"/tmp/$b\" \"$f\" -lm && \"/tmp/$b\"", needs: ("g++", "build-base")),
        KCodeLanguage(id: "java", name: "Java and Kotlin", extensions: ["java", "kt"],
                      keywords: "abstract assert boolean break byte case catch char class const continue default do double else enum extends final finally float for fun if implements import instanceof int interface long native new null object override package private protected public return short static super switch synchronized this throw throws transient true false try val var void volatile when while",
                      lineComment: "//", blockComment: ("/*", "*/")),
        KCodeLanguage(id: "lua", name: "Lua", extensions: ["lua", "luau"],
                      keywords: "and break do else elseif end false for function goto if in local nil not or repeat return then true until while continue print require game script workspace",
                      lineComment: "--", blockComment: ("--[[", "]]"), run: "lua5.4 \"$f\"", needs: ("lua5.4", "lua5.4")),
        KCodeLanguage(id: "ruby", name: "Ruby", extensions: ["rb"],
                      keywords: "alias and begin break case class def do else elsif end ensure false for if in module next nil not or puts redo require rescue retry return self super then true undef unless until when while yield",
                      lineComment: "#", run: "ruby \"$f\"", needs: ("ruby", "ruby")),
        KCodeLanguage(id: "perl", name: "Perl", extensions: ["pl", "pm"],
                      keywords: "my our local sub if elsif else unless while until for foreach return use package print push shift defined undef die warn open close last next",
                      lineComment: "#", run: "perl \"$f\"", needs: ("perl", "perl")),
        KCodeLanguage(id: "go", name: "Go", extensions: ["go"],
                      keywords: "break case chan const continue default defer else fallthrough for func go goto if import interface map nil package range return select struct switch true false type var",
                      lineComment: "//", blockComment: ("/*", "*/"), quotes: "\"'`"),
        KCodeLanguage(id: "rust", name: "Rust", extensions: ["rs"],
                      keywords: "as async await break const continue crate dyn else enum extern false fn for if impl in let loop match mod move mut pub ref return self Self static struct super trait true type unsafe use where while",
                      lineComment: "//", blockComment: ("/*", "*/"), quotes: "\""),
        KCodeLanguage(id: "html", name: "HTML and XML", extensions: ["html", "htm", "xml", "svg", "plist"],
                      keywords: "html head body title meta link script style div span p a img ul ol li table tr td th form input button label select option section header footer main nav h1 h2 h3 h4 h5 h6 canvas svg path class id href src type name value content key string array dict true false",
                      blockComment: ("<!--", "-->")),
        KCodeLanguage(id: "css", name: "CSS", extensions: ["css", "scss"],
                      keywords: "important media import from to keyframes root color background margin padding border display flex grid width height font position absolute relative fixed none block inline auto",
                      blockComment: ("/*", "*/")),
        KCodeLanguage(id: "json", name: "JSON", extensions: ["json"], keywords: "true false null", quotes: "\""),
        KCodeLanguage(id: "yaml", name: "YAML and Config", extensions: ["yml", "yaml", "toml", "ini", "conf", "cfg", "env"], keywords: "true false null yes no on off", lineComment: "#"),
        KCodeLanguage(id: "sql", name: "SQL", extensions: ["sql"],
                      keywords: "select from where insert into values update set delete create table drop alter index primary key foreign references join left right inner outer on group by order having limit and or not null as distinct union SELECT FROM WHERE INSERT INTO VALUES UPDATE SET DELETE CREATE TABLE DROP ALTER INDEX PRIMARY KEY FOREIGN REFERENCES JOIN LEFT RIGHT INNER OUTER ON GROUP BY ORDER HAVING LIMIT AND OR NOT NULL AS DISTINCT UNION",
                      lineComment: "--", blockComment: ("/*", "*/")),
        KCodeLanguage(id: "markdown", name: "Markdown", extensions: ["md", "markdown"], keywords: "", quotes: "`")
    ]

    static func of(_ url: URL) -> KCodeLanguage {
        let ending = url.pathExtension.lowercased()
        return all.first { $0.extensions.contains(ending) } ?? plain
    }

    static let endings: Set<String> = Set(all.flatMap(\.extensions))
}

/// Finds the parts to color. One pattern, so a comment sign inside a string
/// stays a string.
final class KCodeColorer {
    let language: KCodeLanguage
    private let pattern: NSRegularExpression?

    init(_ language: KCodeLanguage) {
        self.language = language
        var parts: [String] = []
        let escape = NSRegularExpression.escapedPattern(for:)
        var comments: [String] = []
        if let (open, close) = language.blockComment { comments.append("\(escape(open))[\\s\\S]*?(?:\(escape(close))|\\z)") }
        if let line = language.lineComment { comments.append((line == "#" ? "(?<![$&\\w])" : "") + "\(escape(line))[^\\n]*") }
        if language.id == "markdown" { comments.append("^>[^\\n]*") }
        parts.append(comments.isEmpty ? "((?!))" : "(\(comments.joined(separator: "|")))")
        let strings = language.quotes.map { quote -> String in
            let q = escape(String(quote))
            return quote == "`" ? "\(q)[^`]*\(q)" : "\(q)(?:\\\\.|[^\\\\\\n\(q)])*\(q)"
        }
        let long = language.id == "python" || language.id == "swift" ? ["\"\"\"[\\s\\S]*?(?:\"\"\"|\\z)"] : []
        let allStrings = long + strings
        parts.append(allStrings.isEmpty ? "((?!))" : "(\(allStrings.joined(separator: "|")))")
        parts.append("(\\b(?:0[xX][0-9a-fA-F]+|\\d+(?:\\.\\d+)?)\\b)")
        let words = language.keywords.split(separator: " ").map { escape(String($0)) }
        parts.append(words.isEmpty ? (language.id == "markdown" ? "(^#{1,6} [^\\n]*|\\*\\*[^*\\n]+\\*\\*)" : "((?!))") : "(\\b(?:\(words.joined(separator: "|")))\\b)")
        parts.append(["plain", "markdown", "json", "yaml"].contains(language.id) ? "((?!))" : "(\\b[A-Za-z_]\\w*(?=\\s*\\())")
        pattern = try? NSRegularExpression(pattern: parts.joined(separator: "|"), options: [.anchorsMatchLines])
    }

    private static let colors: [UIColor] = [
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.50, green: 0.58, blue: 0.68, alpha: 1) : UIColor(red: 0.42, green: 0.48, blue: 0.56, alpha: 1) },
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.62, green: 0.89, blue: 0.56, alpha: 1) : UIColor(red: 0.13, green: 0.48, blue: 0.22, alpha: 1) },
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 1.00, green: 0.76, blue: 0.42, alpha: 1) : UIColor(red: 0.70, green: 0.36, blue: 0.02, alpha: 1) },
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.98, green: 0.55, blue: 0.74, alpha: 1) : UIColor(red: 0.70, green: 0.12, blue: 0.44, alpha: 1) },
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.52, green: 0.80, blue: 1.00, alpha: 1) : UIColor(red: 0.06, green: 0.36, blue: 0.72, alpha: 1) }
    ]

    /// Colors the text in a range, widened to whole lines.
    func color(_ storage: NSTextStorage, in range: NSRange) {
        let all = NSRange(location: 0, length: storage.length)
        guard let pattern, let range = range.intersection(all) else { return }
        storage.beginEditing()
        storage.addAttribute(.foregroundColor, value: UIColor.label, range: range)
        pattern.enumerateMatches(in: storage.string, range: range) { match, _, _ in
            guard let match else { return }
            for (index, color) in Self.colors.enumerated() {
                let part = match.range(at: index + 1)
                if part.location != NSNotFound { storage.addAttribute(.foregroundColor, value: color, range: part); break }
            }
        }
        storage.endEditing()
    }
}
