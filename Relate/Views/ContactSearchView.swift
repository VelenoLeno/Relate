import SwiftUI

struct PeopleView: View {
    @EnvironmentObject private var repository: ContactRepository

    @Binding var path: [String]
    let isQuickAddMenuExpanded: Bool

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                RelatePageHeader(String(localized: "people.title"))
                .padding(.horizontal, RelateTheme.Spacing.screen)
                .padding(.top, RelateTheme.Metrics.pageTop)
                .padding(.bottom, RelateTheme.Metrics.pageHeaderBottom)

                PeopleBrowser(mode: .browse) { contact in
                    path.append(contact.id)
                }
            }
            .blur(radius: isQuickAddMenuExpanded ? 2.4 : 0)
            .allowsHitTesting(!isQuickAddMenuExpanded)
            .animation(
                .easeOut(duration: 0.2),
                value: isQuickAddMenuExpanded
            )
            .navigationDestination(for: String.self) { contactID in
                PersonDetailView(repository: repository, contactID: contactID)
            }
            .toolbar(.hidden, for: .navigationBar)
            .relateScreenChrome()
        }
    }
}
