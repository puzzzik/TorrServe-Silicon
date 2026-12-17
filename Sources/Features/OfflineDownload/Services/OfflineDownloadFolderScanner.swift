import Foundation

enum OfflineDownloadFolderScanner {
    private struct FileKey: Hashable {
        let name: String
        let length: Int64
    }

    static func matches(in folder: URL, files: [NativeTorrentFile]) -> [NativeTorrentFile: URL] {
        let filesByKey = Dictionary(grouping: files.filter { $0.length > 0 }) { file in
            return FileKey(name: file.displayName, length: file.length)
        }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey]
        guard let contents = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [:] }

        let names = Set(filesByKey.keys.map(\.name))
        var candidatesByKey: [FileKey: [URL]] = [:]
        for case let url as URL in contents {
            guard names.contains(url.lastPathComponent),
                  let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true,
                  let length = values.fileSize else { continue }
            let key = FileKey(name: url.lastPathComponent, length: Int64(length))
            candidatesByKey[key, default: []].append(url)
        }

        var matches: [NativeTorrentFile: URL] = [:]
        for (key, files) in filesByKey {
            guard let candidates = candidatesByKey[key] else { continue }
            if files.count == 1, candidates.count == 1 {
                matches[files[0]] = candidates[0]
                continue
            }
            for file in files {
                let path = file.path.split(separator: "/").map(String.init)
                let pathMatches = candidates.filter { candidate in
                    let localPath = candidate.pathComponents.dropFirst(folder.pathComponents.count - 1)
                    return localPath.suffix(path.count).elementsEqual(path)
                }
                if pathMatches.count == 1 {
                    matches[file] = pathMatches[0]
                }
            }
        }
        let matchesByURL = Dictionary(grouping: matches.keys) { matches[$0] }
        return matches.filter { matchesByURL[$0.value]?.count == 1 }
    }
}
