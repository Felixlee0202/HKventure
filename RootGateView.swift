import SwiftUI

struct RootGateView: View {
    @EnvironmentObject var auth: AuthViewModel

    var body: some View {
        Group {
            if auth.isAuthenticated {
                RootTabView()
            } else {
                LoginPage()
            }
        }
        .animation(.default, value: auth.isAuthenticated)
        .transition(.opacity)
    }
}
