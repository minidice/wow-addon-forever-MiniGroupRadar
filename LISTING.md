# 배포 페이지용 문구 / Listing text

CurseForge, Wago 등에 붙여 넣을 요약과 설명입니다. 변경 내역은 `CHANGELOG.md`를 그대로 씁니다.

---

## 요약 (Summary)

**한국어**
> UnrealWorld 친구 방과 호환되는 그룹 위치 공유 + 길드 위치 공유. 쓰던 월드맵은 그대로 둡니다.

**English**
> Share locations in UnrealWorld-compatible groups and with your guild, while keeping your own world map.

---

## 애드온 설명 (Description) — 한국어

### MiniGroupRadar (미니 그룹 레이더)

파티를 맺지 않은 친구, 길드원과 서로의 위치를 공유하는 WoW Forever용 애드온입니다.

UnrealWorld의 친구 방은 파티가 아니어도 위치를 보여 주지만, 월드맵을 통째로 바꾸기 때문에 Leatrix Maps 같은 지도 애드온과 함께 쓸 수 없습니다. MiniGroupRadar는 **위치 공유만** 맡고 쓰던 월드맵은 건드리지 않습니다. UnrealWorld와 같은 규격을 쓰므로 UnrealWorld 사용자와 같은 그룹에서 서로의 위치를 볼 수 있습니다.

#### 그룹
- **만들기 / 입장**: "그룹 만들기"를 누르면 16자 그룹 코드가 생깁니다. 친구에게 코드를 알려 주면 같은 그룹에 들어옵니다.
- **최대 5개**: 참여한 그룹은 계정 전체에서 공유되어, 어느 캐릭터로 접속해도 같은 그룹에 들어갑니다.
- **멤버 위치**: 멤버가 있는 지역이 목록에 나옵니다. 인스턴스 안이면 "인스턴스 지역", 위치를 숨긴 멤버는 "숨김"으로 표시됩니다.
- **내 상태 (캐릭터별, 그룹별)**
  - 온라인: 그룹에 접속하고 내 위치를 보냅니다.
  - 내 위치 숨기기: 그룹에 접속해 다른 멤버 위치는 보지만, 내 위치는 보내지 않습니다.
  - 오프라인: 이 캐릭터는 그 그룹에 접속하지 않습니다.
- **모든 그룹 오프라인**: 이 캐릭터는 어떤 그룹에도 접속하지 않습니다. 켜 둔 동안에도 그룹별 상태를 미리 바꿔 둘 수 있고, 끄는 순간 마지막으로 고른 상태가 적용됩니다.
- **그룹 관리**: 채팅으로 초대, 코드 복사, 이름 변경(그룹 전체에 반영), 나가기.

#### 길드 위치 공유
"길드원에게 위치 공유"(기본 켜짐)가 켜져 있으면 내 위치를 길드에 보냅니다. 많은 애드온이 함께 쓰는 OpenMap 형식이라 UnrealWorld, GuildHelper, MapUtils, OpenMap 계열 애드온을 쓰는 길드원의 지도에 내가 보입니다. 인스턴스 안, 배틀넷 오프라인 표시, 공유를 끈 경우에는 보내지 않고 다른 사람 지도에서 내 위치를 지웁니다. 처음 접속하면 이 사실을 알려 주는 창이 한 번 열립니다.

"길드원 위치 보기"가 켜져 있으면 Forever에서 쓰이는 길드 위치 형식 8가지(UnrealWorld, OpenMap 계열, GuildHelper/MapUtils, GuildMapDots, GuildMap, GuildAtlas, GuildCrest, Kinship)를 모두 읽습니다. 위치를 공유 중인 길드원이 창의 길드 부분에 이름(직업 색)과 지역으로 나옵니다. 인스턴스 안에 있어도 다른 길드원 위치는 계속 받습니다.

#### 월드맵 표시
그룹 멤버와 위치를 공유하는 길드원이 게임 기본 월드맵에 점으로 나옵니다. Leatrix Maps 같은 지도 애드온을 써도 그대로 보입니다. 그룹 멤버는 원, 길드원은 마름모입니다. 직업색이 점 대부분을 채우고 얇은 금색 테두리가 둘러 실제 크기에서도 잘 보이며, 크기는 게임의 파티원 점에 가깝습니다. 창 맨 아래 "지도 점 크기"에서 작게 / 보통 / 크게를 고를 수 있습니다. 마우스를 올리면 이름, 레벨과 직업, 지역, 속한 그룹, 길드 위치를 보낸 애드온이 나옵니다. 같은 파티·공격대원은 게임이 이미 표시하므로 따로 찍지 않습니다.

#### 초대하기
"채팅으로 초대"를 누르면 클릭할 수 있는 그룹 링크가 채팅 입력창에 들어갑니다. 귓속말, 배틀넷 귓속말, 파티, 길드 채팅에서 링크를 받은 사람은 클릭 한 번으로 입장할 수 있습니다. 일반 채팅이나 공개 채널에 올리면 누구나 들어올 수 있으니, 귓속말이나 배틀넷 귓속말로 보내는 것을 추천합니다.

#### 사용법
- 미니맵 버튼을 클릭하거나 `/mgr`을 입력하면 창이 열립니다. 미니맵 버튼은 드래그해서 옮길 수 있습니다.
- `/mgr reset`: 창과 미니맵 버튼 위치를 처음으로 되돌립니다.
- `/mgr test`: 테스트 모드를 켜고 끕니다. 내 길드 위치와 내 주변의 가상 길드원·그룹원이 목록과 지도에 나와서 혼자서도 확인할 수 있습니다. 가상 인물은 다른 사람에게 보내지 않습니다.
- 창의 "그룹", "길드" 제목을 누르면 그 부분을 접고 펼 수 있습니다.
- 설정은 모두 캐릭터마다 따로 저장되고, 참여한 그룹 목록만 모든 캐릭터가 함께 씁니다. "그룹" 제목 옆 (?)에 마우스를 올리면 이 설명이 나옵니다.

#### 다른 애드온과 함께 쓸 때
- **UnrealWorld**가 켜져 있으면 이 애드온의 기능은 모두 꺼지고 UnrealWorld가 맡습니다. 같은 그룹에 두 번 들어가는 일이 없습니다.
- **GuildHelper, MapUtils, OpenMap**이 켜져 있으면 길드 기능만 꺼집니다. 회색 설정에 마우스를 올리면 어느 애드온이 대신 동작하는지 보여 줍니다.

#### 알아 둘 점
- 그룹은 사설 채팅 채널을 씁니다. 그룹 하나가 채팅 채널 한 칸을 차지하며, 채널은 최대 10개입니다.
- 사설 채널은 진영별로 나뉘므로 다른 진영 캐릭터와는 같은 그룹을 쓸 수 없습니다.
- 그룹 위치는 같은 규격을 쓰는 애드온(MiniGroupRadar, UnrealWorld) 사용자끼리만 보입니다.

#### 언어
한국어, 영어. 그 밖의 언어 클라이언트에서는 영어로 표시됩니다.

#### 감사의 말
그룹 기능은 UnrealWorld(제작: rikitikitavyy)의 친구 방 규격을 따르며, 일부 코드는 UnrealWorld의 MIT 라이선스 코드를 바탕으로 합니다. 길드 위치 공유는 OpenMap(MIT)의 위치 형식을 따릅니다. 라이선스 전문은 애드온 폴더의 `LICENSE.txt`에 있습니다. UnrealWorld의 지도 그림은 쓰지 않습니다.

---

## Description — English

### MiniGroupRadar

A WoW Forever addon for sharing locations with friends and guildmates who aren't in your party.

UnrealWorld's friend rooms show locations without a party, but UnrealWorld replaces the whole world map, so it can't be used with map addons such as Leatrix Maps. MiniGroupRadar **only shares locations** and leaves your world map alone. It uses the same format as UnrealWorld, so you and UnrealWorld users in the same group can see each other.

#### Groups
- **Create / join**: "Create group" makes a 16-character group code. Give the code to friends and they join the same group.
- **Up to 5**: joined groups are shared across your account, so every character joins the same groups.
- **Member locations**: the list shows each member's zone, "In instance" inside instances, and "Hidden" for members hiding their location.
- **My status (per character, per group)**
  - Online: join the group and send my location.
  - Hide my location: join and see the others, but don't send my location.
  - Offline: this character doesn't join that group.
- **All groups offline**: this character joins no group. You can still change each group's status while it is on; the last choice applies as soon as you turn it off.
- **Manage group**: invite in chat, copy code, rename (shared with the group), leave.

#### Guild location sharing
With "Share my location with the guild" on (the default), your location goes to your guild in the OpenMap format that many addons share, so guild members using UnrealWorld, GuildHelper, MapUtils or OpenMap-compatible addons see you on their maps. Nothing is sent inside instances, while appearing offline on Battle.net, or with sharing off, and your marker is removed from others' maps. A window tells you about this once, the first time you log in.

With "Show guild members" on, all 8 guild location formats used on Forever (UnrealWorld, OpenMap-compatible, GuildHelper/MapUtils, GuildMapDots, GuildMap, GuildAtlas, GuildCrest, Kinship) are read. Guild members sharing their location are listed in the window's Guild part with their name (in class colour) and zone. Others' locations keep coming while you are inside an instance.

#### World map
Group members and guild members sharing their location show as dots on the default world map, also when you use a map addon such as Leatrix Maps. Group members are circles and guild members diamonds. The class colour fills most of the dot inside a thin gold ring, so it reads clearly at real size, and the dots stay close to the size of the game's party dots. "Map dots" at the bottom of the window picks Small, Normal or Large. Hovering shows name, level and class, zone, groups, and the addon a guild location came from. Party and raid members are left out, since the game shows them already.

#### Inviting
"Invite in chat" puts a clickable group link in the chat box. Anyone who gets it in a whisper, Battle.net whisper, party or guild chat can join with one click. Anyone who sees a code can join, so whispers or Battle.net whispers are the safest place to send it.

#### Usage
- Click the minimap button or type `/mgr` to open the window. Drag the minimap button to move it.
- `/mgr reset`: put the window and minimap button back where they started.
- `/mgr test`: turn test mode on or off. Your own guild location and made-up guild and group members near you show in the list and on the map, so you can check things on your own. Nothing made-up is sent.
- Click the window's "Group" or "Guild" title to fold that part away or open it again.
- Every setting is kept per character; only the joined group list is shared by all your characters. Hover the (?) beside the "Group" title for a reminder.

#### With other addons
- While **UnrealWorld** is enabled, all of this addon's features turn off and UnrealWorld handles them, so you never join a group twice.
- While **GuildHelper, MapUtils or OpenMap** is enabled, only the guild features turn off. Hover a greyed setting to see which addon is handling it.

#### Good to know
- Groups use private chat channels. Each group takes one chat channel slot, and there are 10 at most.
- Private channels are per faction, so characters of the other faction can't share a group with you.
- Group locations are only visible between users of addons that speak the same format (MiniGroupRadar, UnrealWorld).

#### Languages
Korean and English. Other client languages show English.

#### Credits
Groups follow the friend-room format of UnrealWorld (by rikitikitavyy), and parts of the code are based on UnrealWorld's MIT-licensed code. Guild sharing follows OpenMap's (MIT) location format. The full licence is in `LICENSE.txt` in the addon folder. No UnrealWorld map art is used.
