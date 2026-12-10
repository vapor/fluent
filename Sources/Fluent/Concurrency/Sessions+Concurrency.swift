public import FluentKit
public import Vapor

extension Model where Self: SessionAuthenticatable, Self.SessionID == Self.IDValue {
    public static func sessionAuthenticator(
        _ databaseID: DatabaseID? = nil
    ) -> any RequestAuthenticator {
        DatabaseSessionAuthenticator<Self>(databaseID: databaseID)
    }
}

private struct DatabaseSessionAuthenticator<User>: SessionAuthenticator
where User: SessionAuthenticatable, User: Model, User.SessionID == User.IDValue {
    let databaseID: DatabaseID?

    func authenticate(sessionID: User.SessionID, for request: Request) async throws {
//        if let user = try await User.find(sessionID, on: request.db(self.databaseID)) {
//            request.auth.login(user)
//        }
        fatalError()
    }
}
