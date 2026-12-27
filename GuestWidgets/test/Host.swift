// An app that opens the sample extension the way a guest app's process would.
import MachO
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        window?.rootViewController = UIViewController()
        window?.makeKeyAndVisible()
        setbuf(stdout, nil)
        let bundle = Bundle.main.bundlePath
        guard dlopen(bundle + "/KestrelWidgets.dylib", RTLD_NOW | RTLD_GLOBAL) != nil else { print("no engine: \(String(cString: dlerror()))"); exit(1) }
        guard dlopen(bundle + "/SampleWidgets.dylib", RTLD_NOW) != nil else { print("no sample: \(String(cString: dlerror()))"); exit(1) }
        let index = (0..<_dyld_image_count()).first { String(cString: _dyld_get_image_name($0)).hasSuffix("/SampleWidgets.dylib") }!
        let header = UnsafeRawPointer(_dyld_get_image_header(index)!)
        typealias Log = @convention(c) (UnsafePointer<CChar>) -> Void
        typealias Hook = @convention(c) (UnsafeRawPointer, Log?) -> Int32
        typealias Draw = @convention(c) (UnsafeRawPointer, UnsafePointer<CChar>, Log?, (@convention(c) (Bool) -> Void)?, (@convention(c) (Int32) -> Void)?) -> Void
        let all = UnsafeMutableRawPointer(bitPattern: -2)
        let hook = unsafeBitCast(dlsym(all, "kestrel_widgets_hook"), to: Hook.self)
        let draw = unsafeBitCast(dlsym(all, "kestrel_widgets_draw"), to: Draw.self)
        print("hooks: \(hook(header) { print(String(cString: $0)) })")
        let folder = NSHomeDirectory() + "/Documents/out"
        draw(header, folder, { print(String(cString: $0)) }, nil) { count in
            print("DONE \(count)")
            exit(0)
        }
        return true
    }
}
