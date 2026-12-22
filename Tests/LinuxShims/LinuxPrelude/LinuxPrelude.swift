// Linux only. On Apple systems `import Foundation` also brings in CoreFoundation, Combine and the
// URL loading types; Core relies on that in many files. Package.swift imports this module
// implicitly into Core and its tests on Linux (-import-module), which gives the same names.
@_exported import Combine
@_exported import CoreFoundation
@_exported import Foundation
#if canImport(FoundationNetworking)
@_exported import FoundationNetworking
#endif
