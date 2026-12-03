import SwiftUI
import WebKit

/// Connexion : même parcours SSO que la PWA, dans une vue web. Une fois revenu sur la page
/// d'accueil de clios, on récupère le cookie `session` de Flask et on ferme la vue.
struct LoginView: View {
    @EnvironmentObject var store: Store
    @State private var showWeb = false
    @State private var server = Shared.server

    var body: some View {
        ZStack {
            T.bg.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 26).fill(T.surface).frame(width: 96, height: 96)
                    Lc("car", size: 48).foregroundStyle(T.accent)
                }
                Text("CliOS").font(.system(size: 34, weight: .bold)).foregroundStyle(T.text)
                Text("Compagnon de la Clio Edison").foregroundStyle(T.text2)
                Spacer()
                Button { haptic(); showWeb = true } label: {
                    Text("Se connecter avec Lamas").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(T.accent, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(Color(hex: 0x1c1300))
                }
                TextField("Serveur", text: $server)
                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    .font(.footnote).multilineTextAlignment(.center).foregroundStyle(T.text3)
                    .onSubmit { Shared.server = server.trimmingCharacters(in: CharacterSet(charactersIn: "/ ")) }
            }
            .padding(28)
        }
        .sheet(isPresented: $showWeb) {
            NavigationStack {
                LoginWeb { cookie in showWeb = false; store.didLogin(cookie: cookie) }
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("Connexion").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { showWeb = false } } }
            }
        }
    }
}

struct LoginWeb: UIViewRepresentable {
    let done: (String) -> Void

    func makeCoordinator() -> Coord { Coord(done: done) }
    func makeUIView(context: Context) -> WKWebView {
        let w = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        w.navigationDelegate = context.coordinator
        Shared.server = Shared.server.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        w.load(URLRequest(url: URL(string: Shared.server + "/auth/sso/login")!))
        return w
    }
    func updateUIView(_ v: WKWebView, context: Context) {}

    final class Coord: NSObject, WKNavigationDelegate {
        let done: (String) -> Void
        var finished = false
        init(done: @escaping (String) -> Void) { self.done = done }

        func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
            guard !finished, let url = w.url, url.host == Shared.host,
                  !url.path.hasPrefix("/login"), !url.path.hasPrefix("/auth") else { return }
            w.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                guard let c = cookies.first(where: { $0.name == "session" && Shared.host.hasSuffix($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))) }) else { return }
                DispatchQueue.main.async {
                    guard !self.finished else { return }
                    self.finished = true
                    self.done(c.value)
                }
            }
        }
    }
}
