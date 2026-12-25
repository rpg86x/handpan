import AppKit
import WebKit

final class Handpan: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    var window: NSWindow!
    var view: WKWebView!
    let testing = CommandLine.arguments.contains("--test")
    func applicationDidFinishLaunching(_ notification: Notification) {
        let bar = NSMenu()
        func menu(_ title: String, _ actions: [(String, Selector, String)]) {
            let m = NSMenu(title:title)
            let item = NSMenuItem()
            bar.addItem(item)
            item.submenu = m
            for (name, action, key) in actions {
                let button = m.addItem(withTitle:name,action:action,keyEquivalent:key)
                if action == #selector(NSWindow.toggleFullScreen(_:)) { button.keyEquivalentModifierMask = [.control,.command] }
            }
        }
        menu("Handpan", [("About Handpan", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""),
             ("Hide Handpan", #selector(NSApplication.hide(_:)), "h"),
             ("Quit Handpan", #selector(NSApplication.terminate(_:)), "q")])
        menu("Edit", [("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"),
                      ("Select All", #selector(NSText.selectAll(_:)), "a")])
        menu("Window", [("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
             ("Zoom", #selector(NSWindow.performZoom(_:)), ""),
             ("Toggle Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f"),
             ("Close", #selector(NSWindow.performClose(_:)), "w")])
        NSApp.mainMenu = bar
        let size = NSScreen.main?.visibleFrame.size ?? NSSize(width:1120,height:850)
        window = NSWindow(contentRect:NSRect(x:0,y:0,width:min(1120,size.width-40),height:min(930,size.height-65)),
                          styleMask:[.titled,.closable,.miniaturizable,.resizable], backing:.buffered,defer:false)
        window.minSize = NSSize(width:650,height:520)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named:.darkAqua)
        window.title = "Handpan"
        window.center()
        window.setFrameAutosaveName("HandpanMain")
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(self,name:"saveAudio")
        view = WKWebView(frame:window.contentView!.bounds,configuration:config)
        view.navigationDelegate = self
        view.underPageBackgroundColor = .black
        window.contentView = view
        let resources = Bundle.main.resourceURL!
        view.loadFileURL(resources.appendingPathComponent("index.html"),allowingReadAccessTo:resources)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps:true)
        if testing { DispatchQueue.main.asyncAfter(deadline:.now()+12) { exit(2) } }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = action.request.url, url.isFileURL { decisionHandler(.allow); return }
        if action.navigationType == .linkActivated, let url = action.request.url,
           url.scheme == "https", url.host == "urbantechmonk.gumroad.com" { NSWorkspace.shared.open(url) }
        decisionHandler(.cancel)
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.isFileURL == true,
              let info = message.body as? [String:String], let mime = info["mime"],
              let encoded = info["data"], let bytes = Data(base64Encoded:encoded), !bytes.isEmpty else { return }
        let ext = mime.contains("mp4") ? "m4a" : mime.contains("ogg") ? "ogg" : "webm"
        if testing { print("Recording:",ext,bytes.count,"bytes"); exit(0) }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Handpan-\(Int(Date().timeIntervalSince1970)).\(ext)"
        panel.beginSheetModal(for:window) { result in
            guard result == .OK, let url = panel.url else { return }
            do { try bytes.write(to:url,options:.atomic) }
            catch { NSAlert(error:error).runModal() }
        }
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard testing else { return }
        view.callAsyncJavaScript("""
        initAudio();
        spk.comp.disconnect(ctx.destination);
        await ctx.resume();
        recStart();
        document.body.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyA',key:'a',bubbles:true}));
        await new Promise(r=>setTimeout(r,1100));
        recStop();
        while(recorder) await new Promise(r=>setTimeout(r,50));
        const buf=await ctx.decodeAudioData(await new Blob(recChunks).arrayBuffer());
        const peak=buf.getChannelData(0).reduce((a,v)=>Math.max(a,Math.abs(v)),0);
        if(peak < .001 || !document.querySelector('#studioBody button') || !document.querySelector('#pan *')) throw Error('Audio or UI failed');
        return [peak, SONGS.length, ctx.state];
        """, arguments:[:],in:nil,in:.page) { result in
            print(result)
            if case .failure = result { exit(1) }
            webView.evaluateJavaScript("recSave()")
        }
    }
}
let app = NSApplication.shared
let delegate = Handpan()
app.setActivationPolicy(.regular)
app.delegate = delegate
app.run()
