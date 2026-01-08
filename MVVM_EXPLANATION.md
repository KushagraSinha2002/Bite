# MVVM Architecture Explanation

## 🎯 What is MVVM?

**MVVM** = **Model** - **View** - **ViewModel**

Three layers that work together:

```
┌─────────────────────────────────────┐
│            USER                     │
│  (Taps button, sees UI)            │
└──────────────┬──────────────────────┘
               │
               ▼
┌─────────────────────────────────────┐
│            VIEW                     │
│  - SwiftUI Views                    │
│  - UI only (buttons, text, layout)  │
│  - Reads from ViewModel             │
│  - Sends actions to ViewModel       │
└──────────────┬──────────────────────┘
               │ Observes @Published
               │ Sends Intents
               ▼
┌─────────────────────────────────────┐
│         VIEWMODEL                   │
│  - ObservableObject                 │
│  - Business logic                   │
│  - State management (@Published)    │
│  - User intent methods              │
│  - Talks to Models/Services         │
└──────────────┬──────────────────────┘
               │
               ▼
┌─────────────────────────────────────┐
│            MODEL                    │
│  - Data structures                  │
│  - Business rules                   │
│  - Domain entities                  │
│  - (e.g., User, FoodEntry, etc.)    │
└─────────────────────────────────────┘
```

---

## 📁 Folder Organization Strategies

There are **TWO main approaches**:

### **Approach 1: Layer-Based (Traditional)**
Organize by **type** (all Views together, all ViewModels together)

```
Bite/
├── Models/
│   ├── User.swift
│   ├── FoodEntry.swift
│   └── AuthState.swift
│
├── Views/
│   ├── AuthEntryView.swift
│   ├── MeetBiteView.swift
│   └── OnboardingFlowView.swift
│
└── ViewModels/
    ├── AuthEntryViewModel.swift
    ├── MeetBiteViewModel.swift
    └── OnboardingFlowViewModel.swift
```

**Pros:**
- ✅ Easy to find all ViewModels in one place
- ✅ Good for small apps

**Cons:**
- ❌ Hard to navigate related files
- ❌ Adding a feature means editing 3+ folders
- ❌ Poor scalability as app grows

---

### **Approach 2: Feature-Based (What We're Using)**
Organize by **feature** (each feature has its own View + ViewModel)

```
Bite/
├── Features/
│   └── Onboarding/
│       ├── AuthEntry/
│       │   ├── AuthEntryView.swift       (View)
│       │   └── AuthEntryViewModel.swift  (ViewModel)
│       │
│       ├── MeetBite/
│       │   ├── MeetBiteView.swift        (View)
│       │   └── MeetBiteViewModel.swift   (ViewModel)
│       │
│       └── Flow/
│           ├── OnboardingFlowView.swift
│           ├── OnboardingFlowViewModel.swift
│           └── OnboardingStep.swift      (Model)
│
├── Core/
│   ├── Design/                          (Shared design system)
│   └── Localization/                    (Shared strings)
│
└── UI/
    └── Components/                      (Reusable UI components)
```

**Pros:**
- ✅ Related files live together
- ✅ Easy to add/remove features
- ✅ Better for team collaboration
- ✅ Scales well as app grows
- ✅ Industry standard for modern apps

**Cons:**
- ❌ Need to know feature name to find files

---

## 🔄 How MVVM Works in Practice

### Example: AuthEntryView

**1. VIEW (AuthEntryView.swift)**
```swift
struct AuthEntryView: View {
    @StateObject private var viewModel: AuthEntryViewModel
    
    var body: some View {
        Button("Sign in with Apple") {
            viewModel.didTapApple()  // ← Sends intent to ViewModel
        }
    }
}
```

**2. VIEWMODEL (AuthEntryViewModel.swift)**
```swift
final class AuthEntryViewModel: ObservableObject {
    @Published var isLoading = false  // ← State that View observes
    
    private let onAppleSignIn: () -> Void
    
    func didTapApple() {  // ← Receives intent from View
        isLoading = true
        onAppleSignIn()   // ← Calls callback
        isLoading = false
    }
}
```

**3. MODEL (Future - when we have domain data)**
```swift
struct User {
    let id: String
    let email: String
    let name: String
}

enum AuthState {
    case authenticated(User)
    case unauthenticated
    case loading
}
```

---

## 📊 Data Flow

```
User taps button
     │
     ▼
View receives tap
     │
     ▼
View calls: viewModel.didTapApple()
     │
     ▼
ViewModel processes logic
     │
     ├─→ Updates @Published properties
     │   └─→ View automatically re-renders
     │
     └─→ Calls services/network
         └─→ Updates Model
             └─→ ViewModel gets new Model data
                 └─→ Updates @Published
                     └─→ View updates
```

---

## 🎯 Key MVVM Rules

1. **View** should NOT contain business logic
   - ❌ Bad: `if user.isLoggedIn { ... }` in View
   - ✅ Good: `if viewModel.isAuthenticated { ... }` in View

2. **ViewModel** should NOT import SwiftUI
   - ❌ Bad: `import SwiftUI` in ViewModel
   - ✅ Good: Only `import Foundation` and `Combine`

3. **ViewModel** owns state, View observes it
   - ✅ Use `@Published` for state
   - ✅ View uses `@StateObject` or `@ObservedObject`

4. **View** sends intents, ViewModel handles them
   - ✅ View: `Button { viewModel.didTapButton() }`
   - ✅ ViewModel: `func didTapButton() { ... }`

---

## 🏗️ Current Bite App Structure

We're using **Feature-Based** organization:

```
Bite/
├── Features/                    ← Feature modules
│   └── Onboarding/
│       ├── AuthEntry/          ← One feature
│       │   ├── AuthEntryView.swift
│       │   └── AuthEntryViewModel.swift
│       └── MeetBite/           ← Another feature
│           ├── MeetBiteView.swift
│           └── MeetBiteViewModel.swift
│
├── Core/                        ← Shared core utilities
│   ├── Design/
│   │   └── BiteColors.swift    ← Design tokens
│   └── Localization/
│       └── L10n.swift          ← Strings
│
└── UI/                          ← Reusable components
    └── Components/
        ├── PrimaryPillButton.swift
        └── OnboardingBackgroundView.swift
```

**Models will go in:**
- Feature-specific: `Features/Onboarding/Models/User.swift`
- Shared domain: `Core/Models/User.swift` (if used by multiple features)

---

## ✅ Summary

- **MVVM** = Separation of concerns (UI vs Logic vs Data)
- **Folder structure** = Feature-based (what we use) is better than layer-based
- **View** = UI only, observes ViewModel
- **ViewModel** = Business logic, manages state
- **Model** = Data structures (add as needed)

Your app is now following proper MVVM! 🎉
