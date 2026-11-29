import Foundation

/// Google Drive upload client — ROV mode's "Upload to Drive" button.
///
/// Same shape as GoogleFormsService: plain URLSession calls against the
/// Drive v3 REST API using the access token from the shared GoogleAuthStore
/// session. One multipart/related request creates the file directly inside
/// the department's team folder.
public struct DriveService: Sendable {
    private static let uploadAPI = "https://www.googleapis.com/upload/drive/v3/files"

    /// Thrown when the stored Google session lacks Drive access (it predates
    /// the Drive scope being added to the consent). The caller re-consents
    /// (GoogleAuthStore.signIn) and retries the upload once.
    public struct InsufficientPermission: Error, Sendable {}

    public struct DriveError: LocalizedError, Sendable {
        let message: String
        public var errorDescription: String? { message }
        public init(_ message: String) { self.message = message }
    }

    /// The team's Drive folders, one per department. Anyone signing in must
    /// already have Editor access to their department's folder for uploads to
    /// succeed — the Google grant only lets the app act as the signed-in
    /// account; it never grants folder access by itself.
    public static let folderIDs: [Department: String] = [
        .rovMechanical: "1AFkyGSeM2PiocJ3kbWL2a6xwDyWYBF2R",
        .rovElectrical: "1L-Aps9HRgiBNfGvY_109Qp0xvBuEYob5",
        .rovSoftware: "1yFkaghjAzNBM3x1e4D2nLBIVjdeF1ZWa",
        .float: "1g7Z2A4n0NkCI-7N47l436uJijPP-93Qf",
        .gs: "1LggAgGJbGnCrZWG7TWJiberRfFf1Euk0",
        .props: "167vHtMYXsRAMtXhgKHTuBRY3dLnG152F",
        .others: "1g0upCcri2HHjAGNKwqLw58Tz217wZCjc",
        .fullTeam: "1r7TzNlccg3mTkWeZvNS84ZwUVgYMNHsb",
    ]

    public init() {}

    /// Upload one file into `folderID`. Returns the file's web link
    /// (https://drive.google.com/file/d/<id>/view).
    public func uploadFile(name: String, mimeType: String, data: Data,
                           folderID: String, accessToken: String) async throws -> String {
        let boundary = "transcriber-\(UUID().uuidString)"
        var request = URLRequest(url: URL(string: "\(Self.uploadAPI)?uploadType=multipart&fields=id,webViewLink")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/related; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120

        // multipart/related: a JSON metadata part (name + parent folder) then
        // the file bytes — one request, no resumable session to manage.
        let metadata = try JSONSerialization.data(withJSONObject: [
            "name": name,
            "parents": [folderID],
        ])
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Type: application/json; charset=UTF-8\r\n\r\n".utf8))
        body.append(metadata)
        body.append(Data("\r\n--\(boundary)\r\n".utf8))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        request.httpBody = body

        let (responseData, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw DriveError("Could not reach Google Drive.")
        }
        let json = (try? JSONSerialization.jsonObject(with: responseData)) as? [String: Any]
        if http.statusCode >= 400 {
            let message = ((json?["error"] as? [String: Any])?["message"] as? String)
                ?? String(data: responseData.prefix(300), encoding: .utf8) ?? ""
            if http.statusCode == 403 {
                // Most often the account has never granted Drive access;
                // occasionally a genuine folder-permission problem — the
                // message from Google says which.
                throw InsufficientPermission()
            }
            if http.statusCode == 404 {
                throw DriveError("Google Drive can't see the target folder — make sure this "
                                 + "Google account has Editor access to the team's folder.")
            }
            throw DriveError("Google Drive error (\(http.statusCode)): \(message)")
        }
        guard let fileID = json?["id"] as? String else {
            throw DriveError("Google Drive returned no file id.")
        }
        if let link = json?["webViewLink"] as? String, !link.isEmpty {
            return link
        }
        return "https://drive.google.com/file/d/\(fileID)/view"
    }
}
