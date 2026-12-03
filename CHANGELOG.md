# Changelog

## 1.0.0 (2026-12-03)

첫 공개 버전입니다. / First public release.

### 한국어

**그룹 (UnrealWorld 친구 방 호환)**
- UnrealWorld의 친구 방과 같은 규격으로 그룹을 만들고 들어갈 수 있습니다. UnrealWorld를 쓰지 않아도 UnrealWorld 사용자와 같은 그룹에서 서로의 위치를 볼 수 있습니다.
- 16자 그룹 코드로 그룹을 만들거나 입장합니다. 최대 5개까지 들어갈 수 있고, 참여한 그룹은 계정 전체에서 공유됩니다.
- 그룹 멤버 목록에 각 멤버가 있는 지역이 나옵니다. 인스턴스 안에 있으면 "인스턴스 지역", 위치를 숨긴 멤버는 "숨김"으로 표시됩니다.
- 그룹별 내 상태(캐릭터별): 온라인 / 내 위치 숨기기 / 오프라인.
- "모든 그룹 오프라인": 이 캐릭터는 어떤 그룹에도 접속하지 않습니다. 켜 둔 동안에도 그룹별 상태를 미리 바꿔 둘 수 있고, 끄면 마지막으로 고른 상태가 바로 적용됩니다.
- 그룹 관리: 채팅으로 초대(클릭하면 입장 창이 열리는 링크), 코드 복사, 이름 변경(그룹 전체에 반영), 나가기.
- 귓속말, 배틀넷 귓속말, 파티, 길드 채팅에 올라온 그룹 코드를 클릭해 바로 입장할 수 있습니다.
- 입장에 실패하면 이유를 알려 줍니다: 채팅 채널 칸 부족(최대 10개), 비밀번호 오류, 차단됨.

**길드 위치 공유**
- "길드원에게 위치 공유"(기본 켜짐)가 켜져 있으면 내 위치를 길드에 보냅니다. OpenMap 형식이라 UnrealWorld, GuildHelper, MapUtils, OpenMap 계열 애드온을 쓰는 길드원의 지도에 내가 보입니다.
- 움직이는 동안 10초, 서 있으면 60초마다 보냅니다.
- 인스턴스 안, 배틀넷 오프라인 표시, 공유를 끈 경우에는 보내지 않고, 다른 사람 지도에서 내 위치를 지웁니다.
- "길드원 위치 보기"가 켜져 있으면 Forever에서 쓰이는 길드 위치 형식 8가지(UnrealWorld, OpenMap 계열, GuildHelper/MapUtils, GuildMapDots, GuildMap, GuildAtlas, GuildCrest, Kinship)를 모두 읽어, 창의 길드 부분에 이름(직업 색)과 지역을 보여 줍니다. 최대 10명까지 보이고 나머지는 숫자로 표시됩니다. 인스턴스 안에서도 다른 길드원 위치는 계속 받습니다.
- `/mgr test`: 테스트 모드. 내 길드 위치와 내 주변의 가상 길드원 3명, 가상 그룹원 1명이 목록과 지도에 나와서 혼자서도 확인할 수 있습니다. 가상 인물은 다른 사람에게 보내지 않습니다.

**월드맵 표시**
- 그룹 멤버와 위치를 공유하는 길드원을 게임 기본 월드맵(Leatrix Maps 포함)에 점으로 표시합니다. 지역 지도와 대륙 지도에 보입니다.
- 점은 게임의 직업 색으로, 밝은 금색 테두리와 짙은 외곽선, 그림자, 둥근 음영이 있어 지도 위에서 또렷하면서도 지도 그림과 어울립니다.
- 그룹과 길드는 색이 아니라 모양으로 구분합니다. 그룹은 원, 길드는 마름모이고, 둘 다면 그룹으로 표시합니다.
- 파티원이 먼저 보이도록 점을 게임의 파티원 점 크기에 맞췄습니다. 그룹 점은 파티원 점보다 조금 크고, 길드 점은 그보다 작고 살짝 흐립니다.
- 마우스를 올리면 이름, 레벨과 직업, 지역, 속한 그룹, 길드 위치를 보낸 애드온이 나옵니다.
- 같은 파티·공격대원은 게임이 이미 표시하므로 따로 찍지 않습니다. 지도가 열려 있는 동안 2초마다 갱신됩니다.

**창과 설정**
- 미니맵 버튼(드래그로 이동)과 `/mgr` 명령으로 창을 엽니다. `/mgr reset`은 창과 미니맵 버튼 위치를 초기화합니다.
- 창은 그룹 / 길드 두 부분으로 나뉩니다. 제목을 눌러 각 부분을 접을 수 있습니다(기본은 펼침, 캐릭터별로 기억). 그 안의 설정과 그룹 만들기 / 입장은 기본으로 접혀 있습니다.
- 설정은 모두 캐릭터마다 따로 저장되고, 참여한 그룹 목록만 모든 캐릭터가 함께 씁니다. "그룹" 제목 옆 (?)에 마우스를 올리면 이 설명이 나옵니다.

**다른 애드온과 함께 쓸 때**
- UnrealWorld가 켜져 있으면 이 애드온의 기능은 모두 꺼집니다. 그룹은 UnrealWorld가 맡습니다.
- GuildHelper, MapUtils, OpenMap이 켜져 있으면 길드 기능만 꺼집니다. 회색으로 바뀐 설정에 마우스를 올리면 어느 애드온이 대신 동작하는지 보여 줍니다.

**언어**
- 한국어, 영어. 그 밖의 언어 클라이언트에서는 영어로 표시됩니다.

### English

**Groups (UnrealWorld friend-room compatible)**
- Create and join groups that follow UnrealWorld's friend-room format. You don't need UnrealWorld to share locations with UnrealWorld users in the same group.
- Create or join with a 16-character group code. Up to 5 groups; joined groups are shared across your account.
- The member list shows each member's zone, "In instance" inside instances, and "Hidden" for members hiding their location.
- Per-group status for each character: Online / Hide my location / Offline.
- "All groups offline" keeps this character out of every group. You can still change each group's status while it is on; the last choice applies as soon as you turn it off.
- Group actions: invite in chat (a link that opens the join prompt when clicked), copy code, rename (shared with the group), leave.
- Click a group code posted in whispers, Battle.net whispers, party or guild chat to join.
- A failed join tells you why: no free chat channel slot (max 10), wrong password, or banned.

**Guild location sharing**
- With "Share my location with the guild" on (the default), your location goes to your guild in the OpenMap format, so guild members using UnrealWorld, GuildHelper, MapUtils or OpenMap-compatible addons see you on their maps.
- Sent every 10 s while you move, every 60 s while you stand still.
- Not sent inside instances, while appearing offline on Battle.net, or with sharing off; your marker is then removed from others' maps.
- With "Show guild members" on, all 8 guild location formats used on Forever (UnrealWorld, OpenMap-compatible, GuildHelper/MapUtils, GuildMapDots, GuildMap, GuildAtlas, GuildCrest, Kinship) are read, and the window's Guild part lists each member's name (in class colour) and zone. Up to 10 are listed; the rest are counted. Others' locations keep coming while you are inside an instance.
- `/mgr test`: test mode. Your own guild location, 3 made-up guild members and 1 made-up group member near you show in the list and on the map, so you can check things on your own. Nothing made-up is sent.

**World map**
- Group members and guild members sharing their location show as dots on the default world map (also under Leatrix Maps), on zone and continent maps.
- The dot is the game's class colour, with a light gold ring, a dark outline, a shadow and round shading, so it stands out on the map while fitting its art.
- Group and guild differ by shape, not colour: group members are circles, guild members diamonds; group wins when both.
- Party members come first: the dots are sized to the game's own party dots. Group dots are a little larger than a party dot; guild dots are smaller and slightly faded.
- Hover a dot for name, level and class, zone, the groups they are in, and the addon their guild location came from.
- Party and raid members are left out (the game shows them). Dots refresh every 2 s while the map is open.

**Window and settings**
- Open the window from the minimap button (drag to move) or `/mgr`. `/mgr reset` resets the window and minimap button positions.
- The window has a Group part and a Guild part; click a part's title to fold it (open by default, remembered per character). The settings and create / join inside start folded.
- Every setting is kept per character; only the joined group list is shared by all your characters. Hover the (?) beside the "Group" title for a reminder.

**With other addons**
- While UnrealWorld is enabled, all of this addon's features turn off and UnrealWorld handles groups.
- While GuildHelper, MapUtils or OpenMap is enabled, only the guild features turn off. Hover a greyed setting to see which addon is handling it.

**Languages**
- Korean and English. Other client languages show English.
