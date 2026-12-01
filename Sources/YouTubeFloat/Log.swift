import os

/// App-wide loggers. Never log URLs with personal data, cookies or credentials.
enum Log {
    static let web = Logger(subsystem: "local.youtubefloat", category: "web")
    static let session = Logger(subsystem: "local.youtubefloat", category: "session")
}
