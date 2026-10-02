import Foundation

enum MediaFileName {
    static func from(path: String?) -> String? {
        guard let path, !path.isEmpty, !path.hasSuffix("/"), !path.hasSuffix("\\") else {
            return nil
        }
        // Servers may use different mount roots and different operating systems.
        // Retain only the exact filename, never the private filesystem path.
        return path.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init)
    }
}
