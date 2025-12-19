import Foundation
import Combine

final class AuthViewModel: ObservableObject {
    @Published var currentUser: User? = nil
    @Published var errorMessage: String? = nil
    
    var isAuthenticated: Bool { currentUser != nil }
    
    init() {
        if let user = DataManager.shared.loadUser() {
            self.currentUser = user
        }
    }
    
    // MARK: - Auth
    
    func login(email: String, password: String) {
        guard !email.isEmpty, !password.isEmpty else {
            errorMessage = "Email and password required."
            return
        }
        let user = User(
            username: email,
            email: email,
            bio: "Using HKventure"
        )
        DataManager.shared.saveUser(user)
        currentUser = user
        errorMessage = nil
        print("✅ User logged in and saved")
    }
    
    func signup(username: String, email: String, password: String) {
        guard !username.isEmpty, !email.isEmpty, !password.isEmpty else {
            errorMessage = "All fields required."
            return
        }
        let user = User(
            username: username,
            email: email,
            bio: "New to HKventure"
        )
        DataManager.shared.saveUser(user)
        currentUser = user
        errorMessage = nil
        print("✅ User signed up and saved")
    }
    
    func logout() {
        currentUser = nil
        DataManager.shared.deleteUser()
        print("✅ User logged out")
    }
    
    // MARK: - Profile
    
    func updateProfile(username: String? = nil, bio: String? = nil) {
        guard var user = currentUser else { return }
        if let username { user.username = username }
        if let bio { user.bio = bio }
        currentUser = user
        DataManager.shared.saveUser(user)
        print("✅ Profile updated and saved")
    }
}
