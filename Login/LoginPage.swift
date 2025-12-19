//
//  LoginPage.swift
//  HKventure
//
//  Login and signup screen (Light Mode)
//

import SwiftUI

struct LoginPage: View {
    @EnvironmentObject var authViewModel: AuthViewModel
    
    @State private var email = ""
    @State private var password = ""
    @State private var username = ""
    @State private var isSignupMode = false
    
    var body: some View {
        ZStack {
            // Light background
            Color(.systemBackground).ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 30) {
                    Spacer().frame(height: 60)
                    
                    // Logo and Title
                    VStack(spacing: 10) {
                        Image(systemName: "map.fill")
                            .font(.system(size: 70))
                            .foregroundColor(.blue)
                        
                        Text("HKventure")
                            .font(.system(size: 42, weight: .bold))
                            .foregroundColor(.primary)
                        
                        Text("Explore Hong Kong")
                            .font(.system(size: 18))
                            .foregroundColor(.secondary)
                    }
                    .padding(.bottom, 40)
                    
                    // Form
                    VStack(spacing: 20) {
                        if isSignupMode {
                            CustomTextField(
                                placeholder: "Username",
                                text: $username,
                                icon: "person.fill"
                            )
                        }
                        
                        CustomTextField(
                            placeholder: "Email",
                            text: $email,
                            icon: "envelope.fill"
                        )
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        
                        CustomTextField(
                            placeholder: "Password",
                            text: $password,
                            icon: "lock.fill",
                            isSecure: true
                        )
                    }
                    .padding(.horizontal, 30)
                    
                    // Error message
                    if let errorMessage = authViewModel.errorMessage {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.system(size: 14))
                            .padding(.horizontal, 30)
                            .multilineTextAlignment(.center)
                    }
                    
                    // Login/Signup Button
                    Button(action: {
                        if isSignupMode {
                            authViewModel.signup(username: username, email: email, password: password)
                        } else {
                            authViewModel.login(email: email, password: password)
                        }
                    }) {
                        Text(isSignupMode ? "Sign Up" : "Log In")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(
                                LinearGradient(
                                    colors: [.blue, .cyan],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .cornerRadius(16)
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 10)
                    
                    // Toggle Sign Up / Log In
                    Button(action: {
                        withAnimation {
                            isSignupMode.toggle()
                        }
                    }) {
                        HStack(spacing: 4) {
                            Text(isSignupMode ? "Already have an account?" : "Don't have an account?")
                                .foregroundColor(.secondary)
                            Text(isSignupMode ? "Log In" : "Sign Up")
                                .foregroundColor(.blue)
                                .fontWeight(.semibold)
                        }
                        .font(.system(size: 15))
                    }
                    
                    Spacer()
                }
            }
        }
        // Force light mode for this screen
        .preferredColorScheme(.light)
    }
}

// Custom Text Field Component (light-friendly)
struct CustomTextField: View {
    let placeholder: String
    @Binding var text: String
    let icon: String
    var isSecure: Bool = false
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.secondary)
                .frame(width: 20)
            
            if isSecure {
                SecureField(placeholder, text: $text)
                    .foregroundColor(.primary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } else {
                TextField(placeholder, text: $text)
                    .foregroundColor(.primary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.25), lineWidth: 1)
        )
    }
}

#Preview {
    LoginPage()
        .environmentObject(AuthViewModel())
        .preferredColorScheme(.light)
}
