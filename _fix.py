import io
p = 'Sources/API/YTMusicAPI.swift'
s = open(p, encoding='utf-8').read()
old = '        let body = contextBody(extra: ["videoId": videoId])\n        let json = try await post("player", body: body)'
new = '        let datestamp = Int(Date().timeIntervalSince1970 / 86400)\n        let body = contextBody(extra: [\n            "video_id": videoId,\n            "playbackContext": [\n                "contentPlaybackContext": [\n                    "signatureTimestamp": datestamp - 1,\n                ],\n            ],\n        ])\n        let json = try await post("player", body: body)'
assert old in s, 'pattern not found'
s = s.replace(old, new)
open(p, 'w', encoding='utf-8').write(s)
print('done')
