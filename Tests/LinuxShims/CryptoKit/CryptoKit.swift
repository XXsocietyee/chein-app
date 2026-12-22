// Linux only. Apple's swift-crypto implements the CryptoKit API (same types and behaviour)
// under the module name `Crypto`; this target only gives it the name Core imports.
@_exported import Crypto
