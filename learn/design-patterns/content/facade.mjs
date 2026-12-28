const G = 'game/scripts/net/';
const W = 'game/scripts/world/';
const HUB = G + 'server_match_hub.gd';

export default {
  id: 'facade',
  name: 'Facade',
  group: 'Structural',
  level: 'Đã áp dụng',
  report: '7.2.5',
  where: 'Cổng vào các hệ thống trận đấu ở server và cổng vào màn chơi ở client',
  allow: ['PATTERN_DECISIONS'],
  one: 'Đặt một class có giao diện đơn giản trước một nhóm class phức tạp, để bên ngoài gọi một lệnh thay vì tự phối hợp nhiều lệnh.',
  ask: 'Bên ngoài chỉ cần một việc, nhưng bên trong phải gọi nhiều class đúng thứ tự. Ai nhớ thứ tự đó?',

  snippets: {
    init: { file: HUB, start: 31, end: 50, has: 'func _init', title: 'ServerMatchHub._init(): tự tạo và nối bốn hệ con' },
    busy: { file: HUB, start: 64, end: 73, has: 'func _occupied', title: 'ServerMatchHub: một người có đang bận ở trò nào không' },
    tick: { file: HUB, start: 76, end: 82, has: 'One server tick', title: 'ServerMatchHub.tick(): một nhịp cho mọi trận' },
    silence: { file: HUB, start: 85, end: 100, has: 'func _heard', title: 'ServerMatchHub: đếm thời gian một người không gửi phím' },
    football: { file: HUB, start: 157, end: 161, has: 'Both football modes', title: 'bind_room(): bóng đá đi qua lobbies' },
    ready: { file: HUB, start: 192, end: 196, has: 'func member_ready', title: 'ServerMatchHub.member_ready(): trả lại chỗ ngồi' },
    peerLeft: { file: HUB, start: 199, end: 208, has: 'A member is out of its room', title: 'ServerMatchHub.peer_left(): một người rời phòng' },
    netLeave: { file: G + 'net_server.gd', start: 1019, end: 1023, has: 'piano.forget(peer_id)', title: 'NetServer._leave(): một dòng cho phần trận đấu' },
    netWire: { file: G + 'net_server.gd', start: 322, end: 332, has: 'match_hub.basketball.match_saved', title: 'NetServer: những chỗ chạm thẳng vào hệ con' },
    netCut: { file: G + 'net_server.gd', start: 367, end: 372, has: 'moderation.cut = func', title: 'NetServer: khi một người chặn người kia' },
    refs: { file: W + 'level_facade.gd', start: 7, end: 20, has: '@export var level_id', title: 'LevelFacade: các tham chiếu công khai' },
    place: { file: W + 'level_facade.gd', start: 61, end: 76, has: 'Puts the player on spawn', title: 'LevelFacade.place_player(): đặt người chơi vào chỗ' },
    exit: { file: W + 'level_facade.gd', start: 87, end: 96, has: 'The door that leads to', title: 'LevelFacade.exit_to(): tìm cửa dẫn tới một màn' },
    enter: { file: W + 'level_host.gd', start: 77, end: 87, has: 'if target == null', title: 'LevelHost.enter(): client của LevelFacade' },
  },

  stage1: {
    problem: {
      story: 'Đăng ký một lớp học phần cần năm việc: kiểm tra nợ học phí, xét môn tiên quyết, giữ chỗ, ghi thời khóa biểu, gửi email. Trang web tự gọi cả năm class. Rồi app điện thoại cũng cần đăng ký, và lập trình viên chép lại năm dòng đó.',
      pains: [
        'Mỗi màn hình phải biết cả bốn class và nhớ đúng thứ tự gọi.',
        'Các dòng gọi bị chép ở nhiều nơi. Trang web sót một dòng là sinh viên không có email.',
        'Đổi cách gọi `Seats`, hoặc thêm một bước mới, thì phải tìm và sửa mọi màn hình.',
      ],
      before: `class WebPage {
  void onRegister(String sv, String lop) {
    if (tuition.owes(sv)) return;
    if (!rules.passed(sv, lop)) return;
    seats.hold(sv, lop);
    timetable.add(sv, lop);
    mail.confirm(sv, lop);
  }
}
class MobileApp {
  // chép lại năm dòng trên… và quên mail.confirm()
}`,
    },
    idea: [
      'Hỏi xem bên ngoài muốn **một việc trọn vẹn** nào. Ở đây là “đăng ký lớp này”.',
      'Tạo một class đứng trước, tên là `EnrollFacade`. Bên ngoài chỉ cần gọi một phương thức: `enroll()`. Như vậy gọi là có **giao diện đơn giản**. “Giao diện” ở đây là những gì bên ngoài gọi được, không phải màn hình.',
      'Facade giữ các class bên trong. Mỗi class đó gọi là một **subsystem** (hệ con). Facade biết thứ tự và giao việc cho từng hệ con.',
      'Hệ con không biết có facade. Ai cần việc chi tiết vẫn gọi thẳng hệ con được.',
    ],
    analogy: {
      text: 'Bộ phận “một cửa” ở phường: bạn nộp hồ sơ tại một quầy. Nhân viên chuyển cho tư pháp, địa chính, thuế rồi trả kết quả. Các phòng kia vẫn ở đó, người rành việc vẫn có thể đến thẳng.',
      map: [['Quầy một cửa', 'Facade'], ['Tư pháp, địa chính, thuế', 'Subsystem (hệ con)'], ['Người dân', 'Client'], ['“Tôi muốn làm khai sinh”', 'Phương thức mức cao của Facade']],
    },
    after: `class EnrollFacade {                       // Facade
  private final Tuition tuition; private final Rules rules;
  private final Seats seats;     private final Timetable timetable;
  private final Mail mail;
  // hàm tạo nhận năm đối tượng, lược bớt

  boolean enroll(String sv, String lop) {
    if (tuition.owes(sv) || !rules.passed(sv, lop)) return false;
    seats.hold(sv, lop);
    timetable.add(sv, lop);
    mail.confirm(sv, lop);
    return true;
  }
}

class WebPage {                            // Client
  private EnrollFacade office;
  void onRegister(String sv, String lop) { office.enroll(sv, lop); }
}`,
    afterNote: 'App điện thoại cũng chỉ gọi `enroll()`. Khi cách gọi `Seats` thay đổi, bạn sửa ở `EnrollFacade`, các màn hình giữ nguyên. Bản đầy đủ hơn bên dưới có thêm `Rules`: bước xét môn tiên quyết.',
    uml: {
      nodes: [
        { id: 'web', kind: 'class', role: 'Client', name: 'WebPage', members: ['- office: EnrollFacade', '+ onRegister()'], x: 0, y: 0, tip: 'Trang web. Nó chỉ biết một class là `EnrollFacade`. Nó không biết phía sau có học phí hay email.' },
        { id: 'fac', kind: 'class', role: 'Facade', name: 'EnrollFacade', members: ['+ enroll(sv, lop)'], x: 2, y: 0, tip: 'Quầy đăng ký. Nó giữ các hệ con và biết gọi ai trước, ai sau. Nó không làm thay việc của chúng.' },
        { id: 'adm', kind: 'class', role: 'Client cần chi tiết', name: 'AdminTool', members: ['- seats: Seats', '+ addSeats()'], x: 3, y: 0, tip: 'Công cụ của giáo vụ. Nó cần thêm chỗ cho lớp, việc mà facade không có. Vì vậy nó gọi thẳng `Seats`.' },
        { id: 'tui', kind: 'class', role: 'Subsystem', name: 'Tuition', members: ['+ owes(sv)'], x: 0, y: 1, tip: 'Hệ con lo học phí. `owes` nghĩa là “còn nợ không”. Nó không biết có facade.' },
        { id: 'tim', kind: 'class', role: 'Subsystem', name: 'Timetable', members: ['+ add(sv, lop)'], x: 1, y: 1, tip: 'Hệ con ghi thời khóa biểu. Nó không biết có facade.' },
        { id: 'mai', kind: 'class', role: 'Subsystem', name: 'Mail', members: ['+ confirm(sv, lop)'], x: 2, y: 1, tip: 'Hệ con gửi email xác nhận. Nó không biết có facade.' },
        { id: 'sea', kind: 'class', role: 'Subsystem', name: 'Seats', members: ['+ hold(sv, lop)', '+ grow(lop, n)'], x: 3, y: 1, tip: 'Hệ con giữ chỗ. Nó còn có `grow()` để thêm chỗ. Facade không đưa việc này ra, nên `AdminTool` gọi thẳng.' },
      ],
      edges: [
        { from: 'web', to: 'fac', kind: 'assoc', label: 'enroll()', tip: 'Trang web giữ facade trong biến `office` và gọi nó. Client là tên chung của bên đứng ngoài và gọi vào.' },
        { from: 'fac', to: 'tui', kind: 'assoc', label: '', tip: 'Facade biết hệ con. Không có mũi tên ngược lại: hệ con không biết facade.' },
        { from: 'fac', to: 'tim', kind: 'assoc', label: '', tip: 'Facade nhờ `Timetable` ghi lịch.' },
        { from: 'fac', to: 'mai', kind: 'assoc', label: '', tip: 'Facade nhờ `Mail` gửi email.' },
        { from: 'fac', to: 'sea', kind: 'assoc', label: '', tip: 'Facade nhờ `Seats` giữ chỗ.' },
        { from: 'adm', to: 'sea', kind: 'assoc', label: 'gọi thẳng', tip: 'Nét liền vì `AdminTool` giữ một `Seats` trong biến `seats`. Gọi thẳng như vậy là được phép. Facade là lối đi tiện, không phải bức tường.' },
      ],
    },
    seq: {
      title: 'Bên ngoài gọi một câu, bên trong chạy bốn việc',
      actors: [{ id: 'w', name: 'WebPage' }, { id: 'f', name: 'EnrollFacade' }, { id: 't', name: 'Tuition' }, { id: 's', name: 'Seats' }, { id: 'm', name: 'Mail' }],
      steps: [
        { from: 'w', to: 'f', msg: 'enroll(sv, lop)', text: 'Trang web nói điều nó muốn: đăng ký lớp này. Nó không nói phải làm thế nào.' },
        { from: 'f', to: 't', msg: 'owes(sv)', text: 'Facade hỏi học phí trước. Còn nợ thì dừng ngay, chưa giữ chỗ nào.' },
        { from: 'f', to: 's', msg: 'hold(sv, lop)', text: 'Không nợ thì mới giữ chỗ. Thứ tự này do facade nhớ, trang web không phải nhớ.' },
        { from: 'f', to: 'm', msg: 'confirm(sv, lop)', text: 'Tiếp theo facade gọi `Timetable` ghi lịch (không vẽ cho đỡ rối), rồi gửi email. Màn hình nào gọi `enroll` cũng có đủ bước này.' },
        { from: 'f', to: 'w', msg: 'true', ret: true, text: 'Trang web nhận lại một chữ `true`: đăng ký xong.' },
      ],
    },
    principles: [
      ['Least Knowledge (Law of Demeter)', 'Chỉ nói chuyện với “bạn gần”: Client chỉ biết một facade, không phải biết từng hệ con phía sau.'],
      ['Loose coupling', 'Đổi hệ con thì sửa facade, Client không đổi.'],
      ['Composition và delegation', 'Facade giữ hệ con và giao việc, không kế thừa chúng.'],
      ['Coi chừng SRP', 'Facade nên chỉ điều phối. Nhét nghiệp vụ vào thì nó thành god object (class ôm quá nhiều việc).'],
    ],
    pros: ['Bên gọi (Client) ngắn và dễ đọc.', 'Thứ tự gọi nằm ở một chỗ, không bị chép đi chép lại.', 'Khi cần vẫn dùng thẳng hệ con được.'],
    cons: ['Facade phụ thuộc mọi hệ con. Cứ nhét thêm việc vào thì nó thành God object: một class ôm quá nhiều việc.', 'Có thêm một class đứng giữa, phải viết và phải sửa.', 'Việc ít dùng thường không có trên facade. Client cần thì lại phải gọi thẳng hệ con.'],
    avoid: 'Bên trong chỉ có một hai class và chúng vốn dễ dùng. Khi đó facade chỉ chép lại tên phương thức, không giúp gì thêm.',
    recall: [
      ['Facade có ba bên nào? Ai gọi ai?', 'Client gọi Facade, Facade gọi các hệ con. Chỉ một chiều: hệ con không biết có facade.'],
      ['Facade có cấm Client gọi thẳng hệ con không?', 'Không. Facade chỉ thêm một lối đi dễ. Ai cần việc chi tiết vẫn gọi thẳng hệ con.'],
    ],
    feynman: {
      q: 'Giải thích Facade cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng quầy một cửa hay đăng ký môn). Nói rõ: bên trong phức tạp ra sao, bên ngoài chỉ làm gì, và có được đi thẳng vào trong không.',
      points: [
        { id: 'inside', label: 'Bên trong có nhiều bộ phận hoặc nhiều bước', w: 3, any: ['nhiều bước', 'nhiều bộ phận', 'nhiều việc', 'nhiều người', 'nhiều thứ', 'nhiều hệ thống', 'phức tạp', 'nhiều thiết bị', 'nhiều công đoạn', 'nhiều nơi', 'bên trong + rồi'], hint: 'Kể vài việc xảy ra phía sau mà người dùng không thấy.' },
        { id: 'one', label: 'Bên ngoài chỉ cần một thao tác, một đầu mối', w: 4, any: ['một nút', 'một lệnh', 'một lần', 'một thao tác', 'một chỗ', 'một đầu mối', 'một nơi', 'một người', 'chỉ cần', 'chỉ việc', 'chỉ phải', 'đơn giản', 'một câu'], hint: 'Người dùng phải làm đúng mấy việc?' },
        { id: 'open', label: 'Vẫn có thể đi thẳng vào bên trong khi cần', w: 3, any: ['trực tiếp', 'đi thẳng', 'gọi thẳng', 'làm thẳng', 'tự làm', 'tự chỉnh', 'chỉnh tay', 'chỉnh riêng', 'vẫn có thể', 'vẫn được', 'không cấm', 'từng cái'], hint: 'Người rành việc muốn chỉnh riêng một bộ phận thì sao?' },
      ],
      model: 'Nút “Giặt nhanh” trên máy giặt. Bên trong có nhiều bước: cấp nước, quay lồng, xả, vắt, đúng thứ tự. Người dùng chỉ cần bấm một nút. Ai muốn kỹ hơn vẫn có thể tự chỉnh riêng mức nước hay tốc độ vắt.',
    },
    cite: [
      { hf: 254, key: 'complexity of one or more classes', note: 'facade che sự phức tạp' },
      { hf: 260, key: 'still remain available for direct use', note: 'hệ con vẫn dùng thẳng được; khác Adapter ở ý định' },
      { hf: 264, key: 'makes the subsystem easier to use', note: 'định nghĩa Facade' },
      { hf: 265, key: 'talk only to your immediate friends', note: 'Principle of Least Knowledge' },
      { hf: 267, key: 'Law of Demeter', note: 'tên khác của cùng nguyên lý, và cái giá của nó' },
      { hf: 270, key: 'compose the facade with its subsystem', note: 'composition và delegation' },
      { hf: 622, key: 'centralize complex communications', note: 'so với Mediator' },
    ],
  },

  stage2: {
    image: { file: 'door-in.webp', alt: 'Nhân vật vừa bước vào sảnh Tòa A, đứng trên tấm thảm trước cửa', cap: 'Bài này học `ServerMatchHub`. Nó chạy trên máy chủ nên không có hình. Ảnh là một biến thể nhỏ, `LevelFacade`: bạn qua cửa Tòa A, nó đặt nhân vật đúng chỗ.' },
    feature: 'Server chạy cùng lúc trận bóng rổ, cầu lông, bida và các phòng chờ chung. Mỗi loại một class quản lý riêng. Nhưng nhiều sự kiện đụng tới tất cả: mỗi nhịp mô phỏng, có người rời phòng, có người vào lại, đếm số trận đang chơi. `ServerMatchHub` nhận những việc chung đó.',
    why: '`NetServer` đã lo đăng nhập, phòng, chat, bạn bè. Nếu nó còn phải nhớ gọi bốn hệ con cho từng sự kiện thì rất dễ sót một môn. Đây đúng dạng “bên ngoài cần một việc, bên trong cần nhiều lời gọi”. Ở client, `LevelFacade` làm việc tương tự cho một màn chơi.',
    roles: [
      { role: 'Facade', cls: 'ServerMatchHub', file: HUB, duty: 'Quầy chung của mọi trận. Có năm phương thức: `tick()` (chạy một nhịp), `playing()` (đếm trận đang chơi), `bind_room()` (nối một phòng mới mở), `member_ready()` (có người vào phòng xong), `peer_left()` (có người rời phòng). Nó tự tạo bốn hệ con.' },
      { role: 'Subsystem', cls: 'ServerMatches', file: G + 'server_matches.gd', duty: 'Lo các trận bóng rổ ở sân trong phòng.' },
      { role: 'Subsystem', cls: 'ServerBadmintonMatches', file: G + 'server_badminton_matches.gd', duty: 'Lo các trận cầu lông ở sân trong phòng.' },
      { role: 'Subsystem', cls: 'ServerPoolMatches', file: G + 'server_pool_matches.gd', duty: 'Lo các trận bida ở bàn trong phòng.' },
      { role: 'Subsystem', cls: 'ServerMatchLobbies', file: G + 'server_match_lobbies.gd', duty: 'Lo phòng chờ chung: mã trận riêng và lời mời người ở phòng khác. Bóng bàn và bóng đá trực tuyến cũng ở đây.' },
      { role: 'Client', cls: 'NetServer', file: G + 'net_server.gd', duty: 'Phần chính của server. Nó tạo hub và gọi hub khi mở phòng, khi có người vào hoặc rời. “Client” ở đây là bên gọi Facade, không phải máy người chơi.' },
      { role: 'Facade (biến thể)', cls: 'LevelFacade', file: W + 'level_facade.gd', duty: 'Cổng vào một màn chơi, chạy ở máy người chơi. Có `place_player()`, `exit_to()`, `people()`. Nó còn để lộ 23 biến công khai, nên chỉ là biến thể.' },
      { role: 'Client của LevelFacade', cls: 'LevelHost', file: W + 'level_host.gd', duty: 'Đổi màn và nhờ `LevelFacade` đặt người chơi vào chỗ. Sau đó nó phát signal `level_loaded` để `GameShell` nối các hệ thống vào màn mới.' },
    ],
    uml: {
      nodes: [
        { id: 'net', kind: 'class', role: 'Client', name: 'NetServer', file: G + 'net_server.gd', members: ['+ match_hub', '- _open_room()', '- _leave()'], x: 0, y: 0, tip: 'Phần chính của server. Nó gọi hub cho các việc chung. Vẫn còn vài chỗ nó gọi thẳng hệ con.' },
        { id: 'hub', kind: 'class', role: 'Facade', name: 'ServerMatchHub', file: HUB, members: ['+ tick()', '+ playing()', '+ bind_room()', '+ member_ready()', '+ peer_left()'], x: 2, y: 0, tip: 'Quầy chung. Các việc chung như `peer_left()` được nó chia cho bốn hệ con. Nó tạo ra chúng trong `_init()`, tức hàm tạo.' },
        { id: 'bas', kind: 'class', role: 'Subsystem', name: 'ServerMatches', file: G + 'server_matches.gd', members: ['+ match_saved', '+ tick()', '+ peer_left()', '+ uninvite()'], x: 0, y: 1, tip: 'Bóng rổ. `peer_left()` của nó không nhận `dropped`. `dropped` là biến đúng/sai: người này có bị mất kết nối không?' },
        { id: 'bad', kind: 'class', role: 'Subsystem', name: 'ServerBadmintonMatches', file: G + 'server_badminton_matches.gd', members: ['+ leave_other', '+ tick()', '+ peer_left()'], x: 1, y: 1, tip: 'Cầu lông. `leave_other` là một Callable, tức biến chứa một hàm. Hub gắn hàm đó vào.' },
        { id: 'poo', kind: 'class', role: 'Subsystem', name: 'ServerPoolMatches', file: G + 'server_pool_matches.gd', members: ['+ leave_other', '+ tick()', '+ leave()', '+ peer_left()'], x: 2, y: 1, tip: 'Bida có hai phương thức. Tự rời thì gọi `leave()`. Mất kết nối thì gọi `peer_left()`.' },
        { id: 'lob', kind: 'class', role: 'Subsystem', name: 'ServerMatchLobbies', file: G + 'server_match_lobbies.gd', members: ['+ occupied', '+ court_busy', '+ tick()', '+ peer_left()'], x: 3, y: 1, tip: 'Phòng chờ chung. `occupied` hỏi “người này có bận không”, `court_busy` hỏi “sân này có trận chưa”. Nó hỏi ngược ra hub qua Callable. Đây là nét của Mediator.' },
      ],
      edges: [
        { from: 'net', to: 'hub', kind: 'compose', label: 'match_hub', tip: '`NetServer` tạo ra một hub và giữ nó.' },
        { from: 'hub', to: 'bas', kind: 'compose', label: '', tip: 'Hub tạo ra nó trong `_init()` và giữ trong biến `basketball`.' },
        { from: 'hub', to: 'bad', kind: 'compose', label: '', tip: 'Hub tạo ra nó trong `_init()` và giữ trong biến `badminton`.' },
        { from: 'hub', to: 'poo', kind: 'compose', label: '', tip: 'Hub tạo ra nó trong `_init()` và giữ trong biến `pool`.' },
        { from: 'hub', to: 'lob', kind: 'compose', label: '', tip: 'Hub tạo ra nó trong `_init()` và giữ trong biến `lobbies`.' },
        { from: 'net', to: 'bas', kind: 'depend', label: 'match_saved', tip: 'Đường gọi thẳng có thật. `match_saved` là signal “trận đã lưu”. `NetServer` nghe nó ngay ở hệ con: `match_hub.basketball.match_saved`. Ba hệ con kia cũng vậy, không vẽ để đỡ rối.' },
      ],
    },
    seq: {
      title: 'Một người rời phòng giữa trận',
      actors: [{ id: 'n', name: 'NetServer' }, { id: 'h', name: 'ServerMatchHub' }, { id: 'l', name: 'ServerMatchLobbies' }, { id: 'b', name: 'ServerBadmintonMatches' }, { id: 'p', name: 'ServerPoolMatches' }],
      steps: [
        { from: 'n', to: 'n', msg: '_leave(peer_id, dropped)', text: 'Một người rời phòng. Mất kết nối thì `dropped` là true. Tự rời hoặc đổi phòng thì `dropped` là false.', code: { s: 'netLeave', a: 1019, b: 1023 } },
        { from: 'n', to: 'h', msg: 'peer_left(peer_id, dropped)', text: '`NetServer` báo cho hub bằng một dòng. Dòng này dùng chung cho mọi loại trận.', code: { s: 'netLeave', a: 1020, b: 1020 } },
        { from: 'h', to: 'l', msg: 'peer_left(peer_id, dropped)', text: 'Hub bắt đầu báo cho từng hệ con. Phòng chờ chung được báo trước.', code: { s: 'peerLeft', a: 202, b: 202 } },
        { from: 'h', to: 'b', msg: 'peer_left(peer_id, dropped)', text: 'Tiếp theo là bóng rổ (không vẽ). Bóng rổ không nhận `dropped`. Sau đó tới cầu lông, có nhận `dropped`.', code: { s: 'peerLeft', a: 203, b: 204 } },
        { from: 'h', to: 'p', msg: 'peer_left() hoặc leave()', text: 'Bida có hai phương thức: một cho mất kết nối, một cho tự rời. Hub chọn đúng cái cần gọi. `NetServer` không phải biết chuyện này.', code: { s: 'peerLeft', a: 205, b: 208 } },
      ],
    },
    walk: [
      { s: 'init', text: 'Hub **tự tạo** cả bốn hệ con. `NetServer` không phải biết cách tạo chúng. Hub còn gắn cho hệ con vài `Callable`, tức biến chứa một hàm. Nhờ vậy các môn phối hợp được mà không cần biết nhau.', notes: [
        { line: 35, has: 'badminton.leave_other', t: 'Vào trận cầu lông thì phải rời bóng rổ và bida. Cầu lông chỉ gọi `leave_other`. Nó không biết hàm này gọi tới ai.' },
        { line: 47, has: 'lobbies.occupied', t: 'Phòng chờ dùng hàm này để hỏi ngược hub: người này có đang bận không? Đây là nét của Mediator.' }] },
      { s: 'peerLeft', text: 'Đoạn này cho thấy rõ nhất ích lợi của Facade. Bốn hệ con có **cách gọi không giống nhau**. Bên ngoài chỉ thấy một cách gọi.', notes: [{ line: 208, has: 'pool.leave(peer_id)', t: 'Bida khi tự rời: gọi `leave()`, đang đánh dở thì tính là thua. Còn khi mất kết nối giữa trận, `peer_left()` ở trên giữ chỗ để người đó quay lại.' }] },
      { s: 'place', text: 'Đoạn này chạy ở máy người chơi, khi nhân vật qua cửa sang màn khác. `LevelHost` chỉ nói tên điểm đến. `LevelFacade` lo các bước còn lại. Nó chưa che hết: với màn cũ, `LevelHost.enter()` vẫn gọi thẳng `bench_seats.stand()`.', notes: [{ line: 71, has: 'reset_physics_interpolation', t: 'Cho hình hiện ngay ở chỗ mới. Quên dòng này thì nhân vật trượt từ chỗ cũ sang. Bên gọi không cần biết chi tiết đó.' }] },
    ],
    benefits: [
      'Khi có người rời phòng, `NetServer` gọi một dòng thay vì bốn lời gọi khác nhau.',
      'Bóng đá trực tuyến được thêm sau báo cáo: phần xử lý nằm trong phòng chờ, hub thêm vài dòng nối, còn các dòng `NetServer` gọi tới bốn hệ con không đổi.',
      'Đổi scene của một màn thì `LevelHost` và `GameShell` không phải sửa đường dẫn node.',
    ],
    without: '`NetServer` phải tự gọi bốn hệ con ở mỗi nhịp, mỗi lần có người rời và mỗi lần có người vào lại. Riêng số trận đang chơi được hỏi ở ba nơi, thành ba phép cộng giống nhau. Thêm một hệ con mà sót một chỗ thì người rời phòng vẫn giữ ghế, hoặc trận không chạy.',
    withoutCode: `# Phác họa, KHÔNG có trong game
func _leave(peer_id, dropped):
	lobbies.peer_left(peer_id, dropped)
	basketball.peer_left(peer_id)         # không có cờ dropped
	badminton.peer_left(peer_id, dropped)
	if dropped: pool.peer_left(peer_id)   # bida lại khác nữa
	else: pool.leave(peer_id)
	# … và lặp kiểu này cho tick, member_ready, playing`,
    limits: [
      '`NetServer` vẫn chạm thẳng vào hệ con, như `match_hub.basketball.match_saved` hay `match_hub.lobbies.blocked`. Facade cho phép, nhưng coupling chưa hết.',
      'Hub có nét Mediator: nó giữ luật “mỗi người chỉ ở một trận” và các hệ con hỏi ngược ra qua `Callable`.',
      '`_court_busy()` còn `match` theo mã trò. Thêm một hệ con mới phải sửa nhiều phương thức của hub.',
      '`LevelFacade` có 23 biến công khai (22 tham chiếu và `level_id`) nên che giấu ít, gần với một bảng tra cứu (registry) có thêm vài thao tác.',
    ],
    drift: [
      { t: 'Vẫn là **bốn hệ con** như báo cáo. Bóng đá trực tuyến được thêm sau đó nhưng không có hệ con riêng: hub nối nó vào `ServerMatchLobbies`.', s: 'football' },
      { t: 'Hub nay làm thêm một việc báo cáo chưa có: đếm số nhịp một người không gửi phím. Quá `SILENT_TICKS` (300 nhịp, 5 giây) thì hub ngắt kết nối, và chỗ ngồi được giữ như khi rớt mạng. Vậy hub đã có trạng thái và luật riêng, không chỉ chuyển tiếp.', s: 'silence' },
      { t: 'Báo cáo ghi `ServerMatchHub` “khớp với Facade chuẩn”. Nói vậy hơi mạnh: ngay ở commit của báo cáo, hệ con đã gọi ngược ra qua `leave_other`, `occupied`, `court_busy`. Tài liệu `docs/PATTERN_DECISIONS.md` (PD-115) còn xếp class này vào Mediator.', s: 'init' },
      { t: 'Báo cáo trích `place_player()` ở dòng 55–68, nay ở dòng 63–76, thân hàm không đổi. `LevelFacade` có thêm `people()` và `corner_exit` (22 → 23 biến công khai).', s: 'place' },
    ],
    recall: [
      ['Trong game, class nào là Facade, và ai gọi nó?', '`ServerMatchHub`, gọi tắt là hub. `NetServer`, phần chính của máy chủ, gọi hub một dòng. Hub chia việc cho bốn bộ phận: bóng rổ, cầu lông, bida, phòng chờ chung.'],
      ['Các bộ phận còn hỏi nhau qua hub. Vì sao vẫn gọi hub là Facade?', 'Vì `NetServer` gọi hub chỉ để khỏi gọi từng bộ phận. Nhìn từ phía đó, hub là Facade. Giữa các bộ phận với nhau, hub có thêm vai Mediator. Một class đóng được hai vai.'],
    ],
    cite: [{ rp: '7.2.5', note: 'Facade trong đồ án' }, { s: 'init' }, { s: 'peerLeft' }, { s: 'netWire' }, { s: 'place' }],
  },

  quiz: [
    { id: 'fac-q1', stage: 1, level: 1, core: true, q: 'Dấu hiệu nào cho thấy nên nghĩ tới Facade?', options: [
      { t: 'Có nhiều thuật toán cho một việc và cần thay nhau lúc chạy', why: 'Đó là Strategy.' },
      { t: 'Nhiều nơi lặp lại cùng một chuỗi lời gọi tới một nhóm class phức tạp', ok: true, why: 'Đúng: gom chuỗi đó vào một class có giao diện đơn giản.' },
      { t: 'Có một class sẵn dùng nhưng interface không khớp với cái Client cần', why: 'Đó là Adapter: đổi giao diện cho khớp.' },
      { t: 'Một đối tượng đổi và nhiều đối tượng khác phải được báo tin', why: 'Đó là Observer.' } ] },
    { id: 'fac-q2', stage: 1, level: 1, core: true, q: 'Sau khi có Facade, Client còn được gọi thẳng class của hệ con không?', options: [
      { t: 'Không, vì Facade đóng gói và khóa hệ con lại', why: 'Hiểu lầm phổ biến nhất. Facade chỉ thêm một lối đi đơn giản.' },
      { t: 'Không, gọi thẳng thì thiết kế không còn là Facade', why: 'Gọi thẳng làm tăng coupling, nhưng pattern vẫn cho phép.' },
      { t: 'Chỉ được khi class đó kế thừa từ Facade', why: 'Hệ con không kế thừa Facade, nó còn không biết Facade tồn tại.' },
      { t: 'Được, khi Client cần chức năng mà Facade không đưa ra', ok: true, why: 'Đúng: Facade là lối đi tiện, không phải bức tường.' } ] },
    { id: 'fac-q3', stage: 1, level: 2, q: 'Adapter là một pattern khác, cũng đặt một class đứng trước class có sẵn. Khác biệt bản chất giữa Facade và Adapter là gì?', options: [
      { t: 'Ý định: Facade làm cho dễ dùng, Adapter làm cho khớp', ok: true, why: 'Đúng: Adapter hướng tới một interface đã định trước, Facade tự đặt ra interface mới.' },
      { t: 'Số lượng: Facade bọc nhiều class, Adapter chỉ bọc một', why: 'Head First bác bỏ thẳng cách phân biệt này ở trang 260. Facade có thể đứng trước đúng một class phức tạp.' },
      { t: 'Cơ chế: Facade dùng composition, Adapter dùng kế thừa', why: 'Adapter cũng có dạng dùng composition (object adapter).' },
      { t: 'Thời điểm: Facade chọn lúc chạy, Adapter lúc biên dịch', why: 'Không pattern nào được định nghĩa theo cách đó.' } ] },
    { id: 'fac-q12', stage: 1, level: 2, core: true, q: 'Tình huống nào giống Mediator chứ không giống Facade?', options: [
      { t: 'Công ty du lịch nhận một đơn rồi tự đặt vé, đặt phòng, thuê xe', why: 'Đây giống Facade: khách nói một câu, công ty gọi từng bên. Lời gọi đi một chiều.' },
      { t: 'Bạn mua cục chuyển để phích cắm ba chân vừa với ổ hai chân', why: 'Đây giống Adapter: đổi chỗ nối cho khớp.' },
      { t: 'Mỗi người xong việc thì báo điều phối, điều phối gọi người kế tiếp', ok: true, why: 'Đúng: các bên báo ngược lại người đứng giữa để phối hợp với nhau. Đó là hai chiều.' },
      { t: 'Bạn bấm một nút, máy giặt tự lấy nước, giặt, xả rồi vắt', why: 'Đây giống Facade: một nút bên ngoài, nhiều bước đúng thứ tự bên trong.' } ] },
    { id: 'fac-q11', stage: 2, level: 1, core: true, q: 'Vì sao phần quản lý trận đấu ở server hợp với Facade?', options: [
      { t: 'Vì trận đấu cần được lưu lại để sau này quay về như cũ', why: 'Lưu để quay lại là việc của Memento.' },
      { t: 'Vì có người rời phòng là phải báo cho cả bốn bộ phận', ok: true, why: 'Đúng: bên ngoài có một việc, phía sau cần nhiều lời gọi. Hub gom chúng lại.' },
      { t: 'Vì bốn bộ phận là bốn cách làm thay nhau của một việc', why: 'Nhiều cách làm thay nhau là Strategy. Ở đây bốn bộ phận cùng chạy, mỗi bên lo một loại trận.' },
      { t: 'Vì phải cấm server gọi thẳng vào từng bộ phận', why: 'Facade không cấm. `NetServer` vẫn còn vài chỗ nối thẳng vào các bộ phận.' } ] },
    { id: 'fac-q5', stage: 2, level: 1, core: true, q: 'Trong phần quản lý trận đấu ở server, ai là Facade và ai là Client?', options: [
      { t: '`NetServer` là Facade, `ServerMatchHub` là Client', why: 'Ngược: `NetServer` là bên gọi.' },
      { t: '`ServerMatches` là Facade, các môn khác là hệ con', why: '`ServerMatches` chỉ quản lý bóng rổ, ngang hàng với cầu lông và bida.' },
      { t: '`ServerMatchHub` là Facade, `NetServer` là Client', ok: true, why: 'Đúng: `NetServer` gọi hub, hub chia việc cho bốn hệ con.' },
      { t: '`ServerMatchLobbies` là Facade, `NetServer` là hệ con', why: '`ServerMatchLobbies` là một trong bốn hệ con của hub.' } ] },
    { id: 'fac-q6', stage: 2, level: 2, s: 'peerLeft', q: 'Vì sao bida có `if dropped` còn cầu lông thì không?', options: [
      { t: 'Bida có hai phương thức riêng, cầu lông nhận cờ `dropped` rồi tự chia', ok: true, why: 'Đúng: hai hệ con có giao diện không đều nhau và hub che sự khác nhau đó.' },
      { t: 'Cầu lông xử lý rớt mạng giống hệt chủ động rời phòng', why: 'Không: cờ `dropped` được truyền vào, bên trong `peer_left()` của cầu lông có chia hai nhánh.' },
      { t: 'Bida chưa xử lý được trường hợp người chơi rớt mạng', why: 'Có: rớt mạng thì gọi `pool.peer_left()` để giữ chỗ.' },
      { t: '`NetServer` yêu cầu bida phải kiểm tra thêm một lần', why: '`NetServer` chỉ gọi một dòng, không biết bida làm gì.' } ] },
    { id: 'fac-q7', stage: 2, level: 2, s: 'netWire', q: '`NetServer` nối thẳng `match_hub.basketball.match_saved`. Kết luận nào đúng?', options: [
      { t: 'Vậy `ServerMatchHub` không phải Facade', why: 'Facade không cấm truy cập trực tiếp, nên điều này không phủ định pattern.' },
      { t: 'Đoạn code sai và sẽ lỗi khi chạy', why: 'Code chạy đúng. Vấn đề là mức phụ thuộc.' },
      { t: '`NetServer` đang kế thừa từ `ServerMatches`', why: 'Đây là đăng ký nhận signal, không phải kế thừa.' },
      { t: 'Vẫn là Facade, nhưng `NetServer` còn phụ thuộc vào hệ con', ok: true, why: 'Đúng: hợp lệ theo pattern, nhưng trái tinh thần Least Knowledge. Muốn sạch hơn thì để hub phát lại một signal chung.' } ] },
    { id: 'fac-q9', stage: 2, level: 2, s: 'place', q: '`LevelHost` gọi `place_player(spawn_id)`. Nó được che khỏi việc nào?', options: [
      { t: 'Chọn màn chơi sẽ tải và quyết định giữ hay hủy màn cũ', why: 'Việc đó chính `LevelHost.enter()` làm.' },
      { t: 'Kiểm tra với server xem người chơi có được vào tòa nhà không', why: 'Hàm này không gọi server.' },
      { t: 'Tìm điểm đặt, đặt vị trí, dừng chuyển động và quay mặt', ok: true, why: 'Đúng: một lời gọi mức cao thay cho nhiều bước trên điểm đặt và nhân vật. Riêng ghế thì chưa che hết: `enter()` còn tự gọi `bench_seats.stand()` của màn cũ.' },
      { t: 'Phát tiếng mở cửa và chạy hiệu ứng chuyển cảnh', why: 'Phần đó nằm ở `GameShell`, không có trong hàm này.' } ] },
    { id: 'fac-q10', stage: 2, level: 3, s: 'silence', q: 'Đoạn này được thêm vào hub sau khi viết báo cáo. Nó gợi ra rủi ro thiết kế nào?', options: [
      { t: 'Hub bắt đầu giữ trạng thái và luật riêng, có thể phình thành god object', ok: true, why: 'Đúng: facade được phép thông minh thêm một chút, nhưng cứ dồn luật vào thì nó mất vai trò điều phối đơn giản.' },
      { t: 'Hub không còn là Facade vì Facade không được có biến riêng', why: 'Không có luật đó. Facade được phép có phần xử lý riêng.' },
      { t: 'Các hệ con phải kế thừa hub để đọc được `_quiet`', why: 'Hệ con không dùng `_quiet`.' },
      { t: '`NetServer` phải tự đếm lại nên code bị lặp', why: '`NetServer` chỉ gắn hàm `silent`; việc đếm nằm trọn trong hub.' } ] },
  ],

  cards: [
    { id: 'fac-c1', stage: 1, f: 'Facade giải quyết bài toán gì?', b: 'Client phải tự gọi nhiều class, đúng thứ tự. Facade là một class đứng phía trước, có giao diện đơn giản. Client chỉ còn gọi một câu.' },
    { id: 'fac-c2', stage: 1, f: 'Các class phía sau có biết Facade không? Client có bị cấm gọi thẳng chúng không?', b: 'Không và không. Facade biết các class phía sau (hệ con), chúng không biết Facade. Client vẫn gọi thẳng hệ con được khi cần.' },
    { id: 'fac-c3', stage: 1, f: 'Facade, Adapter, Proxy: phân biệt bằng một câu mỗi cái?', b: 'Facade: đưa ra cách gọi mới, dễ dùng hơn. Adapter: đổi cách gọi cho khớp với bên đang chờ. Proxy: giữ nguyên cách gọi, đứng trước để kiểm soát truy cập.' },
    { id: 'fac-c4', stage: 1, f: 'Facade hay Mediator: câu hỏi phân biệt nhanh?', b: 'Các class bên trong có gọi ngược ra class đứng giữa không? Không thì là Facade. Có, để phối hợp với nhau, thì là Mediator.' },
    { id: 'fac-c5', stage: 2, f: 'Facade nằm ở đâu trong game?', b: 'Ở server: `ServerMatchHub` đứng trước bốn hệ con lo trận đấu, `NetServer` gọi nó. Ở máy người chơi: `LevelFacade` đứng trước một màn chơi, đây là biến thể.' },
    { id: 'fac-c6', stage: 2, f: 'Phía sau `ServerMatchHub` là bốn bộ phận nào?', b: 'Bóng rổ (`ServerMatches`), cầu lông (`ServerBadmintonMatches`), bida (`ServerPoolMatches`) và phòng chờ chung (`ServerMatchLobbies`).' },
    { id: 'fac-c9', stage: 2, f: 'Vì sao server cần `ServerMatchHub`? Không có thì sao?', b: 'Có người rời phòng là phải báo cả bốn bộ phận. Không có hub, `NetServer` phải tự gọi từng cái ở nhiều chỗ. Sót một cái thì người đã đi vẫn giữ chỗ.' },
    { id: 'fac-c8', stage: 2, f: 'Hai điểm yếu nên tự nhận về Facade trong game?', b: 'Một: `NetServer` vẫn còn vài chỗ nối thẳng vào các bộ phận, không qua hub. Hai: hub có thêm vai Mediator, vì các bộ phận hỏi nhau qua nó.' },
  ],

  viva: [
    { id: 'fac-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Facade pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'prob', label: 'Vấn đề: hệ con nhiều class, Client phải tự phối hợp', w: 3, any: ['phức tạp', 'rắc rối', 'khó xài', 'khó dùng', 'mớ class', 'nhiều class', 'nhiều lớp', 'nhiều bộ phận', 'các class phía sau', 'mấy class phía sau', 'nhiều hệ con', 'nhiều đối tượng', 'nhiều thành phần', 'nhiều lời gọi', 'đúng thứ tự', 'biết quá nhiều', 'subsystem', 'complex', 'đống class', 'đống lớp', 'đúng trình tự', 'phải gọi + class', 'gọi nhiều', 'hàng loạt', 'nhiều bước', 'cồng kềnh', 'rối rắm', 'rối tung', 'rối loạn', 'client phải biết', 'phải tự gọi', 'nhiều phòng', 'bốn phòng', 'nhiều nơi', 'nhiều thao tác', 'phải gọi nhiều'], hint: 'Trước khi có Facade, Client phải biết và phải làm những gì?' },
        { id: 'simple', label: 'Giải pháp: một class đưa ra giao diện đơn giản, mức cao', w: 4, any: ['giao diện đơn giản', 'interface đơn giản', 'đơn giản hóa', 'đơn giản hơn', 'dễ dùng', 'dễ sử dụng', 'một phương thức', 'một điểm truy cập', 'một cổng', 'một đầu mối', 'một lời gọi', 'gọi một hàm', 'cổng vào', 'mức cao', 'simplified', 'unified', 'mặt tiền', 'một nút', 'một hàm', 'một câu', 'một cửa', 'dễ gọi', 'dễ xài', 'lễ tân', 'cấp cao', 'giao diện chung', 'giao diện dễ', 'tiện lợi', 'đơn giản cho client', 'chỉ nói', 'đứng trước + gọi', 'cách gọi đơn giản', 'chỉ gọi một class', 'gọi class đó', 'chỉ cần gọi'], hint: 'Class đứng phía trước đưa ra cái gì cho Client?' },
        { id: 'open', label: 'Facade ủy quyền xuống hệ con; hệ con không biết Facade và vẫn dùng thẳng được', w: 3, any: ['ủy quyền', 'delegate', 'giao việc', 'chuyển lời gọi', 'chia việc', 'gọi xuống', 'không biết facade', 'không khóa', 'không cấm', 'một chiều', 'facade phối hợp', 'facade điều phối', 'facade tự phối hợp', 'vẫn + gọi thẳng', 'vẫn + trực tiếp', 'gọi thẳng được', 'dùng thẳng được', 'không ai ngăn', 'không chặn', 'không hề biết có', 'không biết có', 'vẫn gọi được', 'vẫn dùng được', 'sai từng', 'không tự làm', 'facade gọi', 'gọi giúp', 'gọi + giúp mình', 'làm giúp', 'đi giúp', 'lo gọi', 'lo hết', 'gọi mấy cái bên trong', 'gọi mấy class', 'gọi các class', 'phòng giúp', 'vẫn vào thẳng', 'không cần biết là có', 'không cần biết có', 'quầy gọi', 'quầy lo', 'gọi các class bên trong', 'gọi các lớp bên trong', 'không bắt buộc', 'vẫn dùng', 'vẫn có thể', 'chuyển yêu cầu', 'chuyển tiếp', 'không phụ thuộc vào facade', 'không phụ thuộc facade'], hint: 'Facade tự làm hay giao cho ai? Hệ con có bị khóa lại không?' },
      ],
      wrong: [{ any: ['facade khóa', 'cấm client', 'client bị cấm', 'bắt buộc phải đi qua facade', 'bắt buộc phải qua facade', 'khóa hệ con', 'client không được gọi + bắt buộc', 'client không được gọi + bảo mật', 'client không thể gọi trực tiếp + bắt buộc', 'cấm gọi thẳng'], fix: 'Facade không khóa hệ con. Client cần chức năng sâu vẫn gọi thẳng được.' },
        { any: ['báo tin cho', 'báo cho người đứng giữa', 'báo cho class đứng giữa', 'báo cho một class đứng giữa', 'báo cho một người đứng giữa', 'bảo class khác làm'], fix: 'Đó là Mediator. Với Facade, bên ngoài gọi vào. Các class phía sau không báo lại.' }],
      model: 'Facade dùng khi một việc cần nhiều class của một hệ con phức tạp phối hợp đúng thứ tự, và Client phải biết quá nhiều. Ta đặt phía trước một class đưa ra giao diện đơn giản, đặt tên theo việc Client muốn. Client gọi một phương thức, Facade ủy quyền xuống từng class theo đúng thứ tự. Phụ thuộc chỉ đi một chiều: hệ con không biết Facade. Hệ con cũng không bị khóa, ai cần chi tiết vẫn dùng trực tiếp được. Lợi ích chính là giảm coupling cho Client.',
      memo: 'Một cửa phía trước, nhiều phòng phía sau, cửa phụ không khóa.',
      follow: [
        { miss: 'open', q: 'Có Facade rồi, Client có còn được gọi thẳng class bên trong không? Vì sao?', points: [
          { id: 'yes', label: 'Được, Facade không khóa hệ con', w: 5, any: ['vẫn được', 'vẫn có thể', 'có thể gọi', 'có thể dùng', 'không khóa', 'không cấm', 'vẫn gọi', 'vẫn dùng', 'vẫn cho phép', 'facade cho phép', 'dạ được', 'dạ có', 'được chứ', 'gọi được chứ', 'gọi được ạ', 'không chặn', 'đâu có chặn', 'đâu có cấm', 'đâu có khóa', 'gọi luôn', 'đi thẳng được', 'thì được', 'vẫn là public', 'vẫn truy cập', 'không ngăn', 'không giấu', 'không bắt buộc', 'không đóng gói'], hint: 'Facade là lối đi tiện hay là bức tường?' },
          { id: 'why', label: 'Vì có Client cần chức năng Facade không đưa ra', w: 5, any: ['chi tiết', 'chức năng khác', 'nâng cao', 'không đưa ra', 'không có trên facade', 'chức năng sâu', 'đầy đủ', 'đặc biệt', 'ít dùng', 'chỉnh sâu', 'thông số', 'facade không có', 'rất riêng', 'việc riêng', 'không hỗ trợ', 'không cung cấp', 'tùy chỉnh', 'chỉnh riêng', 'kỹ hơn', 'sâu hơn', 'đặc thù', 'cụ thể hơn', 'facade chưa có'], hint: 'Facade có đưa ra mọi chức năng không?' } ],
          wrong: [{ any: ['không được gọi thẳng', 'không được gọi trực tiếp', 'dạ không được', 'không được ạ', 'không được nữa', 'không gọi thẳng được', 'bị khóa', 'bị cấm', 'bắt buộc phải qua facade', 'bắt buộc phải đi qua facade', 'chỉ được gọi facade', 'chỉ được gọi qua facade'], fix: 'Vẫn được. Facade chỉ thêm một lối đi dễ, không khóa lối cũ.' }],
          model: 'Vẫn được. Facade chỉ đưa ra các thao tác hay dùng. Client cần chức năng chi tiết mà Facade không có thì gọi thẳng hệ con, đổi lại là phụ thuộc nhiều hơn.' },
        { q: 'Nhược điểm lớn nhất của Facade là gì và em phòng thế nào?', points: [
          { id: 'god', label: 'Phình thành god object, phụ thuộc mọi hệ con', w: 5, any: ['god object', 'phình', 'quá lớn', 'ôm', 'quá nhiều việc', 'quá nhiều trách nhiệm', 'phụ thuộc mọi', 'phụ thuộc tất cả', 'thùng rác', 'lớn dần', 'to dần', 'cái gì cũng', 'cả ngàn dòng', 'dính với tất cả', 'béo', 'cồng kềnh', 'biết hết', 'ngày càng to', 'ngày càng lớn', 'cũng thêm vào', 'quá nhiều hàm', 'quá nhiều phương thức', 'gắn với tất cả', 'to ra', 'khổng lồ', 'quá nhiều chức năng'], hint: 'Nếu mỗi nhu cầu mới lại thêm một phương thức thì sao?' },
          { id: 'split', label: 'Chỉ điều phối, không chứa nghiệp vụ; hoặc chia nhiều facade', w: 5, any: ['chỉ điều phối', 'không chứa nghiệp vụ', 'không nhét', 'chia nhỏ', 'chia facade', 'nhiều facade', 'tách facade', 'tách ra', 'chỉ chuyển tiếp', 'chỉ gọi xuống', 'chỉ được gọi xuống', 'cho nó chỉ gọi', 'không viết luật', 'không để luật', 'không viết logic', 'không chứa logic', 'cắt thành', 'vài facade', 'facade nhỏ', 'chỉ có lời gọi', 'không có tính toán', 'không có luật', 'không chứa', 'tách thành', 'chỉ gọi'], hint: 'Một hệ con có được có nhiều hơn một facade không?' } ],
          model: 'Facade dễ phình thành god object vì phụ thuộc mọi hệ con. Phòng bằng cách để nó chỉ điều phối, không chứa nghiệp vụ, và chia nhiều facade theo nhóm chức năng khi cần.' },
      ] },
    { id: 'fac-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Facade cho phần quản lý trận đấu? Nếu không dùng thì sao?',
      points: [
        { id: 'why', label: 'Một việc ở ngoài đụng tới cả bốn bộ phận quản lý trận', w: 3, any: ['bốn bộ phận', '4 bộ phận', 'bốn hệ con', '4 hệ con', 'cả bốn', 'cả 4', 'bốn class', 'bốn lớp', 'bốn hệ thống', 'bốn bên', 'nhiều bộ phận', 'nhiều hệ con', 'nhiều hệ thống', 'bốn chỗ', 'các bộ phận', 'từng bộ phận', 'nhiều loại trận', 'nhiều môn', 'từng môn', 'mỗi môn', 'mọi loại trận', 'bóng rổ + cầu lông', 'bóng rổ + bida', 'cầu lông + bida'], hint: 'Có người rời phòng thì phải báo cho những ai?' },
        { id: 'bad', label: 'Không dùng: NetServer tự gọi ở nhiều chỗ, dễ sót một bộ phận', w: 4, any: ['sót', 'quên', 'thiếu một', 'gọi thiếu', 'tự gọi', 'phải gọi từng', 'phải gọi cả', 'gọi từng cái', 'gọi từng bộ phận', 'nhiều chỗ', 'nhiều nơi', 'lặp lại', 'lặp code', 'chép lại', 'vẫn giữ chỗ', 'còn giữ chỗ', 'ghế ma', 'giữ ghế', 'kẹt chỗ', 'phải nhớ', 'biết quá nhiều', 'rối'], hint: 'Thử để máy chủ tự gọi từng bộ phận. Chuyện gì dễ xảy ra?' },
        { id: 'good', label: 'Dùng rồi: NetServer gọi một dòng, hub chia việc', w: 3, any: ['một dòng', 'một câu', 'một lời gọi', 'một lần', 'một hàm', 'một phương thức', 'một chỗ', 'một đầu mối', 'chỉ gọi một', 'chỉ nói với hub', 'giao cho hub', 'nó báo hết', 'hub lo', 'hub chia', 'hub báo', 'hub gọi', 'hub sẽ', 'hub tự', 'facade lo', 'facade gọi', 'facade chia', 'đơn giản hơn', 'gọn hơn', 'chỉ cần gọi', 'chỉ gọi hub'], hint: 'Có hub rồi thì máy chủ phải gọi mấy dòng?' },
      ],
      model: 'Server có bốn bộ phận quản lý trận: bóng rổ, cầu lông, bida và phòng chờ chung. Khi một người rời phòng, cả bốn đều phải được báo. Nếu không dùng Facade, NetServer phải tự gọi từng bộ phận ở nhiều chỗ. Sót một bộ phận thì người đã đi vẫn giữ chỗ trong trận. Em đặt ServerMatchHub đứng trước. NetServer chỉ gọi một dòng, hub báo đủ cả bốn.',
      memo: 'Một người rời phòng, bốn bên phải biết.',
      follow: [
        { miss: 'bad', q: 'Để `NetServer` tự gọi bốn bộ phận thì cũng chỉ bốn dòng. Có gì không ổn?', points: [
          { id: 'rep', label: 'Phải lặp lại ở nhiều chỗ và dễ sót một bộ phận', w: 10, any: ['nhiều chỗ', 'nhiều nơi', 'nhiều lần', 'lặp', 'chép', 'sót', 'quên', 'thiếu', 'phải nhớ', 'giữ chỗ', 'ghế ma', 'khó sửa', 'dễ sai'], hint: 'Ngoài lúc rời phòng, còn lúc nào phải gọi cả bốn?' } ],
          model: 'Không chỉ một chỗ cần gọi. Lúc có người vào, lúc có người rời, lúc đếm số trận đều phải gọi cả bốn. Các dòng đó bị lặp lại, và rất dễ sót một bộ phận.' },
        { q: 'Dùng Facade ở đây có điểm gì chưa trọn vẹn?', points: [
          { id: 'lim', label: 'NetServer còn vài chỗ nối thẳng vào các bộ phận, hoặc hub có thêm vai Mediator', w: 10, any: ['gọi thẳng', 'nối thẳng', 'chạm thẳng', 'trực tiếp', 'vẫn phụ thuộc', 'mediator', 'hỏi ngược', 'gọi ngược', 'hai vai', 'phình', 'ôm nhiều', 'phải sửa hub', 'sửa trong hub'], hint: '`NetServer` có luôn đi qua hub không?' } ],
          model: 'NetServer vẫn còn vài chỗ không đi qua hub. Ví dụ, để biết khi nào một trận được lưu kết quả, nó nối thẳng tới cả bốn bộ phận. Hub cũng có thêm vai Mediator, vì các bộ phận hỏi nhau qua nó.' },
      ] },
    { id: 'fac-v10', level: 'co-ban', kind: 'khac', q: 'Facade khác Mediator ở chỗ nào? Cả hai đều có một class đứng giữa nhiều class khác.',
      points: [
        { id: 'fac', label: 'Facade: lời gọi đi một chiều, để bên ngoài dễ gọi', w: 4, any: ['lễ tân', 'một chiều', '1 chiều', 'facade + đơn giản', 'facade + dễ gọi', 'facade + dễ dùng', 'facade + dễ xài', 'facade + dễ hơn', 'facade + gọn', 'facade + cho bên ngoài', 'facade + bên ngoài gọi', 'facade + cho dễ', 'facade giúp + dễ', 'facade + cho client', 'facade + từ ngoài vào', 'facade + gọi xuống', 'facade + ở ngoài', 'facade + người ngoài', 'facade + đỡ phải', 'facade + khỏi phải', 'facade + ngoài gọi vào', 'quầy + một câu'], hint: 'Trong chuyện cái quầy, ai gọi ai? Có chiều ngược lại không?' },
        { id: 'med', label: 'Mediator: các bên báo ngược lại để phối hợp với nhau', w: 4, any: ['mediator + ăn khớp', 'mediator + thành viên', 'hai chiều', '2 chiều', 'báo ngược', 'gọi ngược', 'hỏi ngược', 'báo lại', 'báo cho người đứng giữa', 'báo cho trưởng nhóm', 'báo trưởng nhóm', 'phối hợp với nhau', 'phối hợp giữa', 'mediator + phối hợp', 'mediator + báo', 'mediator + điều phối', 'mediator + giao tiếp', 'mediator + trao đổi', 'mediator + nói chuyện', 'mediator + liên lạc', 'mediator + qua lại', 'nói chuyện với nhau', 'giao tiếp với nhau'], hint: 'Trong nhóm bài tập lớn, bạn làm xong thì báo ai?' },
        { id: 'know', label: 'Class phía sau Facade không biết Facade; các bên của Mediator thì báo tin cho người đứng giữa', w: 2, any: ['không biết facade', 'không biết có facade', 'không biết có quầy', 'không biết quầy', 'không cần biết có', 'không biết tới facade', 'không biết đến facade', 'không hề biết', 'không báo lại', 'không báo ngược', 'không báo gì', 'không gọi ngược', 'không gọi lại', 'báo tin cho', 'báo cho nó', 'báo cho người đứng giữa', 'báo trưởng nhóm', 'báo cho trưởng nhóm', 'phối hợp với nhau'], hint: 'Phòng giữ chỗ có cần biết là có cái quầy không?' },
      ],
      wrong: [{ any: ['khác nhau ở số lượng class', 'khác nhau ở số class', 'khác ở số lượng class', 'khác nhau ở số lượng'], fix: 'Số lượng class không quyết định. Hãy nhìn chiều gọi: chỉ ngoài gọi vào, hay bên trong cũng báo ra.' }],
      swap: 'Bạn đang nói ngược. Facade thì bên ngoài gọi vào, một chiều. Mediator thì các bên bên trong báo cho người đứng giữa, rồi người đó bảo bên khác làm tiếp.',
      sides: [
        { name: ['facade', 'facede'], says: ['một chiều', '1 chiều', 'từ ngoài vào', 'từ bên ngoài vào', 'ngoài gọi vào', 'bên ngoài gọi', 'giúp bên ngoài', 'cho bên ngoài', 'phục vụ bên ngoài', 'phục vụ người ở ngoài', 'phục vụ người ngoài', 'giúp client', 'cho client', 'client gọi', 'dễ gọi', 'gọi cho dễ', 'gọi đơn giản', 'gọi cho đơn giản', 'giao diện đơn giản', 'gọi xuống', 'không báo lại', 'không báo ngược', 'không gọi ngược', 'quầy', 'lễ tân', 'một cửa', 'mặt tiền', 'sinh viên nói', 'bốn phòng', 'giáo vụ', 'máy giặt', 'công ty du lịch'] },
        { name: ['mediator', 'meditor'], says: ['ăn khớp', 'hai chiều', '2 chiều', 'báo ngược', 'báo lại', 'gọi ngược', 'hỏi ngược', 'báo tin', 'báo cho nó', 'báo cho người đứng giữa', 'bên trong báo', 'các bên báo', 'trong báo ra', 'trưởng nhóm', 'trưởng bàn', 'phối hợp với nhau', 'phối hợp giữa', 'nói chuyện với nhau', 'giao tiếp với nhau', 'liên lạc với nhau', 'trao đổi với nhau', 'hỏi nhau', 'bảo class khác', 'bảo bên khác', 'bảo bạn khác', 'bảo người khác', 'làm tiếp', 'bạn kế tiếp', 'người kế tiếp'] },
      ],
      model: 'Cả hai đều có một class đứng giữa, nhưng khác mục đích. Facade làm cho bên ngoài dễ gọi. Lời gọi đi một chiều: Client gọi Facade, Facade gọi các class phía sau. Các class đó không biết có Facade. Mediator thì giúp các class bên trong phối hợp với nhau. Chúng báo tin cho nó, rồi nó bảo class khác làm tiếp, nên là hai chiều. Trong game, ServerMatchHub là Facade khi nhìn từ NetServer, và có thêm nét Mediator giữa các bộ phận.',
      memo: 'Facade: ngoài gọi vào. Mediator: trong báo ra.',
      follow: [
        { miss: 'med', q: 'Cho tôi một ví dụ đời thường của Mediator. Ai báo cho ai?', points: [
          { id: 'tell', label: 'Các bên báo cho người đứng giữa', w: 5, any: ['báo', 'nói với', 'gửi cho', 'gọi cho', 'nhắn', 'hỏi'], hint: 'Một bạn trong nhóm làm xong thì làm gì?' },
          { id: 'next', label: 'Người đứng giữa bảo bên khác làm tiếp', w: 5, any: ['bảo', 'làm tiếp', 'giao cho', 'phân công', 'điều phối', 'nhắc', 'chuyển cho', 'gọi người', 'cho phép', 'sắp xếp', 'truyền lại'], hint: 'Trưởng nhóm nghe tin rồi làm gì?' } ],
          model: 'Trưởng nhóm bài tập lớn. Bạn nào làm xong thì báo trưởng nhóm, trưởng nhóm bảo bạn kế tiếp làm. Các bạn không phải tự nhắc nhau.' },
        { q: 'Adapter cũng đứng trước class có sẵn. Nó khác Facade chỗ nào?', points: [
          { id: 'ada', label: 'Adapter: đổi cách gọi cho khớp với bên đang chờ', w: 5, any: ['khớp', 'tương thích', 'chuyển đổi', 'vừa với', 'phù hợp', 'đổi giao diện', 'đổi interface', 'đổi cách gọi', 'cục chuyển', 'ổ cắm', 'phích'], hint: 'Phích ba chân mà ổ hai chân thì cần gì?' },
          { id: 'fac', label: 'Facade: làm cho dễ gọi hơn', w: 5, any: ['đơn giản', 'dễ gọi', 'dễ dùng', 'dễ xài', 'dễ hơn', 'gọn', 'một câu', 'một lời gọi', 'gom'], hint: 'Cái quầy giúp sinh viên điều gì?' } ],
          swap: 'Bạn đang nói ngược. Adapter đổi cách gọi cho khớp với bên đang chờ. Facade tạo cách gọi mới cho dễ dùng.',
          sides: [
            { name: ['facade'], says: ['đơn giản', 'dễ gọi', 'dễ dùng', 'dễ xài', 'gọn', 'một câu', 'một lời gọi', 'quầy'] },
            { name: ['adapter'], says: ['khớp', 'tương thích', 'chuyển đổi', 'vừa với', 'đổi giao diện', 'đổi interface', 'đổi cách gọi', 'cục chuyển', 'ổ cắm', 'phích'] },
          ],
          model: 'Khác mục đích. Adapter đổi cách gọi cho khớp với thứ bên kia đang chờ, như cục chuyển ổ cắm. Facade tạo cách gọi mới, đơn giản hơn, cho cả nhóm class phía sau.' },
      ] },
    { id: 'fac-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Facade ở đâu? Chỉ rõ Facade, các hệ con và Client.',
      points: [
        { id: 'feat', label: 'Chức năng: quản lý các trận đấu trực tuyến ở server', w: 2, any: ['trận đấu', 'các trận', 'mọi trận', 'quản lý trận', 'quản lý mấy trận', 'trực tuyến', 'online', 'phòng chờ', 'loại trận', 'đấu với nhau'], hint: 'Cụm này lo tính năng nào của game?' },
        { id: 'fac', label: 'Facade là ServerMatchHub', w: 3, any: ['servermatchhub', 'server match hub', 'match hub', 'match_hub', 'facade là hub', 'facade là cái hub', 'hub là facade', 'hub đóng vai facade'], hint: 'Class nào nhận các việc chung của mọi môn?' },
        { id: 'sub', label: 'Kể được ít nhất hai hệ con', w: 3, any: ['servermatches + serverbadmintonmatches', 'servermatches + serverpoolmatches', 'servermatches + servermatchlobbies', 'serverbadmintonmatches + serverpoolmatches', 'serverpoolmatches + servermatchlobbies', 'serverbadmintonmatches + servermatchlobbies', 'bóng rổ + cầu lông', 'bóng rổ + bida', 'cầu lông + bida', 'cầu lông + phòng chờ', 'bida + phòng chờ', 'basketball + badminton', 'badminton + pool', 'bóng rổ + phòng chờ', 'bóng rổ + sảnh', 'cầu lông + sảnh', 'bida + sảnh', 'bóng rổ + bi a', 'cầu lông + bi a', 'bóng rổ + billiards', 'basketball + pool', 'bóng rổ + badminton'], hint: 'Bốn hệ con ứng với những môn nào?' },
        { id: 'cli', label: 'Client là NetServer', w: 2, any: ['netserver', 'net server', 'net_server'], hint: 'Class nào gọi hub khi có người rời phòng?' },
      ],
      wrong: [
        { any: ['netserver là facade', 'net server là facade', 'facade là netserver', 'facade là net server', 'servermatches là facade', 'facade là servermatches'], fix: 'Facade là `ServerMatchHub`. `ServerMatches` là hệ con lo bóng rổ.' },
        { any: ['netserver là facade', 'net server là facade', 'facade là netserver', 'facade là net server', 'servermatchhub là client', 'match hub là client', 'hub là client'], fix: '`NetServer` là Client, tức là bên gọi hub.' },
      ],
      model: 'Facade chính nằm ở server, phần quản lý các trận đấu trực tuyến. Facade là ServerMatchHub. Bốn hệ con là ServerMatches cho bóng rổ, ServerBadmintonMatches cho cầu lông, ServerPoolMatches cho bida và ServerMatchLobbies cho phòng chờ chung. Client là NetServer. Ví dụ có người rời phòng thì NetServer gọi hub một dòng, hub báo lại cho cả bốn. Ở máy người chơi còn có LevelFacade. Nó đặt nhân vật đúng chỗ khi qua cửa, nhưng che giấu ít nên chỉ là biến thể.',
      memo: 'NetServer gọi hub, hub chia bốn.',
      follow: [
        { miss: 'sub', q: 'Hub đứng trước những hệ con nào? Kể ít nhất hai và nói mỗi cái lo việc gì.', points: [
          { id: 'names', label: 'Hai hệ con trở lên', w: 10, any: ['bóng rổ + cầu lông', 'bóng rổ + bida', 'bóng rổ + phòng chờ', 'cầu lông + bida', 'cầu lông + phòng chờ', 'bida + phòng chờ', 'servermatches + serverbadmintonmatches', 'servermatches + serverpoolmatches', 'serverpoolmatches + servermatchlobbies', 'bóng rổ + sảnh', 'cầu lông + sảnh', 'bida + sảnh', 'bóng rổ + bi a', 'cầu lông + bi a', 'servermatches + servermatchlobbies', 'serverbadmintonmatches + serverpoolmatches', 'basketball + badminton', 'badminton + pool', 'basketball + pool'], hint: 'Mỗi môn chơi tại sân có một class riêng.' } ],
          model: 'ServerMatches lo bóng rổ, ServerBadmintonMatches lo cầu lông, ServerPoolMatches lo bida, ServerMatchLobbies lo phòng chờ chung.' },
        { q: 'Hub tự tạo bốn hệ con, không nhận chúng từ bên ngoài. Như vậy được gì, mất gì?', points: [
          { id: 'gain', label: 'Được: Client gọn, không phải biết cách lắp', w: 5, any: ['gọn', 'không phải biết', 'không cần biết', 'đơn giản', 'tự nối', 'lắp ráp', 'che cách tạo', 'một chỗ', 'khỏi lo', 'khỏi phải', 'không phải lo', 'không cần thấy', 'không phải ráp', 'không phải lắp', 'tiện cho', 'tiện hơn', 'chỉ cần new', 'rất nhẹ', 'nhẹ hơn', 'dễ dùng', 'giấu bên trong', 'được giấu', 'chỉ cần tạo', 'netserver chỉ', 'không phải khởi tạo', 'không cần khởi tạo'], hint: '`NetServer` có phải biết thứ tự tạo và nối các hệ con không?' },
          { id: 'lose', label: 'Mất: gắn chặt với class cụ thể, khó thay khi kiểm thử', w: 5, any: ['gắn chặt', 'phụ thuộc class cụ thể', 'phụ thuộc lớp cụ thể', 'class cụ thể', 'lớp cụ thể', 'khó test', 'khó kiểm thử', 'khó thay', 'khó mock', 'coupling', 'dính cứng', 'dính chặt', 'viết cứng', 'gắn cứng', 'hard code', 'hardcode', 'không thay được', 'không đổi được', 'đồ giả', 'giả vào', 'không linh hoạt', 'kém linh hoạt', 'ghi cứng', 'phụ thuộc trực tiếp', 'đối tượng giả', 'kiểm thử + khó', 'test + khó', 'muốn đổi + sửa hub'], hint: 'Muốn đưa một hệ con giả vào để test thì sao?' } ],
          model: 'Được là NetServer gọn, không phải biết cách lắp và nối bốn hệ con. Mất là hub gắn chặt với các class cụ thể, khó thay bằng đối tượng giả khi kiểm thử.' },
      ] },
    { id: 'fac-v4', level: 'ung-dung', s: 'peerLeft', q: 'Nhìn vào `peer_left()`: một người rời phòng thì chuyện gì xảy ra, và Facade che giấu điều gì ở đây?',
      points: [
        { id: 'one', label: 'NetServer chỉ gọi một lần, hub chia cho cả bốn hệ con', w: 4, any: ['một lời gọi', 'gọi một lần', 'một dòng', 'gọi một hàm', 'cả bốn', 'bốn hệ con', '4 hệ con', 'lần lượt', 'chia cho', 'chia xuống', 'hub gọi từng', 'hub báo', 'hub chia', 'hub đi báo', 'hub tự gọi', 'hub tự chia', 'xuống từng hệ con', 'đúng một hàm', 'đúng một dòng', 'đúng một lần', 'nói một câu', 'báo từng bên', 'hub gọi', 'hub thông báo', 'hub sẽ', 'một phương thức', 'hub lo', 'hub xử lý', 'hub phân', 'hub một lần', 'hub truyền', 'hub chuyển'], hint: 'Bên ngoài gọi mấy lần, bên trong gọi mấy lần?' },
        { id: 'flag', label: 'Phân biệt rớt mạng và chủ động rời bằng cờ dropped', w: 3, any: ['dropped', 'rớt mạng', 'mất kết nối', 'mất mạng', 'chủ động rời', 'tự rời', 'rớt kết nối', 'tự thoát', 'chủ động thoát', 'lý do rời', 'bấm thoát', 'bấm rời'], hint: 'Tham số thứ hai nói lên điều gì?' },
        { id: 'diff', label: 'Che việc các hệ con có cách gọi khác nhau (bida tách hai phương thức)', w: 3, any: ['cách gọi khác', 'khác nhau', 'không giống nhau', 'không đều', 'pool.leave', 'leave + peer_left', 'hai phương thức', 'hai hàm', 'bida + riêng', 'bóng rổ không nhận', 'không đồng đều', 'mỗi bên một kiểu', 'mỗi môn một kiểu', 'mỗi hệ con một kiểu', 'bida có hai', 'bóng rổ thì + bida', 'khác biệt', 'xử lý khác', 'xử lý riêng', 'cách riêng', 'giữ chỗ'], hint: 'So lời gọi tới bóng rổ, cầu lông và bida.' },
      ],
      wrong: [{ any: ['netserver gọi từng hệ con', 'netserver tự gọi bốn', 'netserver gọi cả bốn'], fix: '`NetServer` chỉ gọi `match_hub.peer_left()`. Chính hub mới gọi từng hệ con.' }],
      model: 'NetServer chỉ gọi một dòng là match_hub.peer_left, kèm cờ dropped cho biết người đó rớt mạng hay chủ động rời. Hub gọi lần lượt cả bốn hệ con: phòng chờ, bóng rổ, cầu lông, bida. Điều được che là các hệ con có cách gọi khác nhau: bóng rổ không nhận cờ dropped, cầu lông có nhận, còn bida tách thành hai phương thức, rớt mạng thì peer_left để giữ chỗ, chủ động rời thì leave. NetServer không cần biết những khác biệt đó.',
      memo: 'Ngoài một dòng, trong bốn kiểu.',
      follow: [
        { q: 'Nếu bỏ hub, để `NetServer` tự gọi bốn hệ con thì hại gì? Cũng chỉ vài dòng thôi mà.', points: [
          { id: 'rep', label: 'Lặp lại ở nhiều sự kiện: tick, vào lại, đếm trận', w: 5, any: ['lặp lại', 'bị lặp', 'lặp code', 'lặp ở', 'nhiều chỗ', 'nhiều nơi', 'tick', 'member_ready', 'playing', 'nhiều sự kiện', 'mỗi sự kiện', 'chép', 'chỗ nào cũng', 'bốn dòng', 'đâu chỉ một chỗ', 'đâu phải chỉ một chỗ', 'nhiều thời điểm', 'nhiều lần', 'lặp đi', 'trùng lặp', 'nhiều hàm', 'phải viết lại'], hint: 'Chỉ có sự kiện rời phòng cần gọi cả bốn hệ con thôi sao?' },
          { id: 'miss', label: 'Dễ sót một hệ con, NetServer phình và phụ thuộc nhiều hơn', w: 5, any: ['sót', 'quên', 'phình', 'phụ thuộc', 'coupling', 'biết chi tiết', 'dài hơn', 'phải biết', 'bỏ lọt', 'lọt', 'bỏ qua một', 'thiếu một', 'phải nhớ', 'dễ nhầm', 'dễ thiếu', 'phải hiểu', 'không nhớ hết', 'càng nặng', 'nặng hơn'], hint: 'Khi thêm một hệ con mới, người viết phải nhớ điều gì?' } ],
          model: 'Không chỉ một chỗ: tick, member_ready, playing cũng phải gọi cả bốn, nên chuỗi lời gọi bị lặp ở nhiều nơi. Thêm hệ con mới rất dễ sót một chỗ, và NetServer phải biết chi tiết từng môn.' },
      ] },
    { id: 'fac-v5', level: 'tinh-huong', q: 'Nhóm muốn thêm môn bóng chuyền trực tuyến với một class quản lý trận riêng. Em sửa ở đâu, và `NetServer` có phải sửa không?',
      points: [
        { id: 'sub', label: 'Viết hệ con mới, tạo và giữ nó trong hub', w: 3, any: ['hệ con mới', 'tạo class', 'tạo một class', 'tạo lớp', 'viết class', 'viết một class', 'khai báo trong hub', 'class mới', 'lớp mới', 'thêm class', 'thêm một class', 'thêm hệ con', 'thêm lớp', '_init', 'tạo trong hub', 'hệ con thứ năm', 'hub tạo', 'tạo nó', 'viết thêm một', 'class bóng chuyền', 'lớp bóng chuyền', 'class quản lý trận', 'volleyball', 'viết lớp', 'viết một lớp', 'tạo một lớp', 'thêm một lớp', 'lớp quản lý', 'khởi tạo nó'], hint: 'Ai tạo và giữ các class quản lý trận?' },
        { id: 'hub', label: 'Sửa các phương thức của hub để gọi thêm hệ con', w: 4, any: ['sửa hub', 'sửa servermatchhub', 'sửa trong hub', 'trong hub', 'trong servermatchhub', 'tick', 'peer_left', 'member_ready', 'bind_room', 'court_busy', 'phương thức của hub', 'hàm của hub', 'hub phải', 'hub + gọi thêm', 'cập nhật servermatchhub', 'phương thức chung', 'hàm chung', 'gọi nó trong'], hint: 'Những phương thức nào đang gọi đủ bốn hệ con?' },
        { id: 'net', label: 'NetServer gần như không đổi, trừ vài dòng nối match_saved', w: 3, any: ['gần như không', 'hầu như không', 'ít phải sửa', 'sửa rất ít', 'sửa ít', 'không phải sửa luồng', 'chỉ nối', 'match_saved', 'một hai dòng', 'netserver + vài dòng', 'netserver + chỉ thêm', 'netserver + để nguyên', 'netserver + giữ nguyên', 'netserver + nối thêm', 'netserver + không đổi', 'netserver + không phải đổi', 'netserver vẫn gọi hub', 'netserver + đụng ít', 'netserver + ít đụng', 'phần lớn để nguyên', 'netserver + rất ít', 'netserver + hầu như', 'netserver + chỉ cần thêm', 'netserver + ít thay đổi', 'netserver + chỉ phải', 'netserver + một ít'], hint: 'Nhìn chỗ `NetServer` đăng ký nhận kết quả trận.' },
      ],
      wrong: [{ any: ['không sửa gì cả', 'không phải sửa file nào', 'dạ không phải sửa gì', 'dạ không cần sửa gì', 'nên không phải sửa gì', 'nên không cần sửa gì', 'không phải sửa chỗ nào', 'hub không phải sửa', 'hub không cần sửa', 'hub tự nhận'], fix: 'Hub vẫn phải sửa ở nhiều phương thức, và `NetServer` vẫn phải nối `match_saved`. Facade khoanh vùng thay đổi, không xóa nó.' }],
      model: 'Em viết một hệ con mới cho bóng chuyền rồi tạo nó trong _init của ServerMatchHub. Sau đó sửa các phương thức của hub để gọi thêm nó: tick, playing, bind_room, member_ready, peer_left, phần kiểm tra sân bận, và luật mỗi người một trận (leave_other, _occupied, _playing). Phòng (NetRoom) cũng cần thêm một kênh cho môn mới. NetServer gần như không đổi: các lời gọi hub giữ nguyên, chỉ thêm vài dòng nối match_saved để lưu kết quả và cộng điểm. Vậy hub chưa đạt Open/Closed, nhưng thay đổi được khoanh vào một class.',
      memo: 'Facade gom chỗ sửa, không xóa chỗ sửa.',
      follow: [
        { q: 'Bóng đá trực tuyến được thêm sau báo cáo. Nó có thành hệ con thứ năm không?', points: [
          { id: 'no', label: 'Không, vẫn bốn hệ con', w: 4, any: ['không thành', 'không ạ', 'không phải', 'không có hệ con', 'không + lobbies', 'không + phòng chờ', 'vẫn bốn', 'vẫn 4', 'vẫn là bốn', 'bốn hệ con', 'dạ không', 'dạ chưa', 'vẫn có bốn', 'không tăng', 'không có class', 'không có lớp', 'không tạo', 'không thêm'], hint: 'Đếm số biến hệ con đầu file hub.' },
          { id: 'lob', label: 'Đi qua ServerMatchLobbies', w: 6, any: ['lobbies', 'servermatchlobbies', 'phòng chờ', 'sảnh'], hint: 'Trong `bind_room()`, signal của bóng đá nối vào đâu?' } ],
          model: 'Không, vẫn là bốn hệ con. Bóng đá đi qua ServerMatchLobbies: trong bind_room, các signal của room.football được nối vào lobbies.' },
        { miss: 'net', q: 'Kết quả trận bóng chuyền muốn được cộng điểm thì ai phải nghe signal, và nối ở đâu?', points: [
          { id: 'where', label: 'NetServer nối match_saved của hệ con mới', w: 10, any: ['netserver', 'net server', 'match_saved'], hint: 'Xem bốn dòng nối kết quả trận hiện có.' } ],
          model: 'NetServer phải nối match_saved của hệ con mới, giống bốn dòng hiện có cho bóng rổ, cầu lông, bida và phòng chờ.' },
      ] },
    { id: 'fac-v6', level: 'tinh-huong', s: 'netCut', q: 'Khi một người chặn người khác, `NetServer` gọi thẳng `match_hub.basketball.uninvite(…)`. Như vậy có phá vỡ Facade không? Em có sửa không?',
      points: [
        { id: 'ok', label: 'Không phá vỡ: Facade không cấm gọi thẳng', w: 4, any: ['không phá', 'không cấm', 'không khóa', 'vẫn là facade', 'vẫn được phép', 'vẫn cho phép', 'cho phép gọi', 'cho phép truy cập', 'hợp lệ', 'không vi phạm pattern', 'không sai', 'không sao', 'không vỡ', 'không phạm', 'đâu có cấm', 'đâu cấm', 'đâu có khóa', 'để ngỏ', 'chẳng cấm', 'chưa phá', 'vẫn được', 'không mất', 'không đến mức', 'không bắt buộc'], hint: 'Pattern này có đòi hỏi mọi lời gọi phải đi qua nó không?' },
        { id: 'lod', label: 'Cái giá: NetServer biết thêm hệ con, trái Least Knowledge', w: 3, any: ['least knowledge', 'demeter', 'coupling', 'phụ thuộc', 'ràng buộc', 'biết thêm', 'biết quá nhiều', 'biết về bóng rổ', 'biết tới hệ con', 'biết hệ con', 'gắn với', 'dính với', 'dính vào', 'phải biết + basketball', 'phải biết trong hub', 'bạn thân', 'biết quá sâu', 'biết chi tiết', 'biết cấu trúc', 'biết bên trong'], hint: 'Đếm số dấu chấm trong lời gọi. Nguyên lý nào nói về điều này?' },
        { id: 'fix', label: 'Cách sửa: thêm một phương thức vào hub rồi NetServer gọi hub', w: 3, any: ['thêm phương thức', 'thêm một phương thức', 'thêm hàm', 'thêm một hàm', 'đưa vào hub', 'gom vào hub', 'phương thức trên hub', 'hàm trên hub', 'hub có thêm', 'chuyển vào hub', 'để hub gọi', 'để hub lo', 'cho hub một hàm', 'hàm trong hub', 'hub một hàm', 'viết một hàm', 'viết thêm hàm', 'viết hàm', 'thêm method', 'hub tự', 'đẩy vào hub', 'phương thức mới', 'hàm mới', 'phương thức + trong hub', 'phương thức + vào hub', 'bổ sung + phương thức', 'bổ sung + hàm', 'bổ sung cho hub'], hint: 'Nếu muốn `NetServer` không nhắc tới bóng rổ nữa thì đặt lời gọi này ở đâu?' },
      ],
      wrong: [{ any: ['facade bị phá', 'phá vỡ facade rồi', 'thì không còn là facade', 'nên không còn là facade', 'vậy không còn là facade', 'mất facade rồi', 'phá facade rồi', 'phá rồi ạ'], fix: 'Facade cho phép truy cập trực tiếp. Vấn đề ở đây là mức phụ thuộc, không phải pattern bị mất.' }],
      model: 'Không phá vỡ. Facade không cấm gọi thẳng hệ con, nó chỉ đưa ra lối đi đơn giản hơn. Nhưng lời gọi này có cái giá: NetServer biết thêm rằng có hệ con bóng rổ và nó có uninvite, tức là tăng coupling và trái với Least Knowledge. Nếu sửa, em thêm một phương thức vào hub, ví dụ “hủy lời mời giữa hai người”, để hub tự gọi phòng chờ và bóng rổ. Việc này đáng làm khi có môn thứ ba cũng có lời mời.',
      memo: 'Được phép, nhưng có giá.',
      follow: [
        { q: 'Vậy cứ thêm hết mọi thao tác vào hub cho sạch, được không?', points: [
          { id: 'no', label: 'Không nên: hub phình thành god object', w: 6, any: ['god object', 'phình', 'quá lớn', 'quá nhiều', 'ôm', 'không nên', 'cái chợ', 'không làm vậy', 'dạ không', 'quá dài', 'dài và khó', 'bản sao', 'cồng kềnh', 'mất ý nghĩa', 'mất luôn ý nghĩa', 'quá to', 'khó bảo trì', 'không hợp lý', 'khổng lồ', 'không còn đơn giản', 'em nghĩ là không', 'hết đơn giản'], hint: 'Mỗi nhu cầu mới thêm một phương thức thì hub sẽ ra sao?' },
          { id: 'rule', label: 'Chỉ đưa vào việc chung cho nhiều hệ con hoặc hay dùng', w: 4, any: ['việc chung', 'dùng chung', 'nhiều hệ con', 'hay dùng', 'thường dùng', 'thông dụng', 'lặp lại', 'nhiều nơi', 'nhiều môn', 'môn nào cũng', 'cùng cần', 'gọi đi gọi lại', 'gọi nhiều lần', 'hay gọi', 'chỉ thêm', 'chỉ đưa', 'phổ biến'], hint: 'Loại thao tác nào đáng có mặt trên facade?' } ],
          model: 'Không nên. Hub sẽ phình thành god object. Chỉ đưa vào những việc chung cho nhiều hệ con hoặc lặp lại ở nhiều nơi; thao tác riêng của một môn thì gọi thẳng vẫn ổn.' },
      ] },
    { id: 'fac-v7', level: 'phan-bien', kind: 'bay', q: 'Một người vào sân cầu lông thì hub cho họ rời trận bóng rổ và bida. Phòng chờ chung còn hỏi ngược hub: “người này có đang bận không?”. Đó là việc của Mediator, tài liệu dự án cũng ghi vậy. Sao em gọi là Facade?',
      points: [
        { id: 'admit', label: 'Thừa nhận hub có nét Mediator', w: 3, any: ['đúng là', 'thừa nhận', 'thầy nói đúng', 'cô nói đúng', 'có nét mediator', 'có tính chất mediator', 'có phần mediator', 'một phần mediator', 'là việc của mediator', 'làm việc của mediator', 'công nhận', 'có một phần', 'vừa là', 'cả hai', 'không thuần', 'có giống mediator', 'khá giống mediator', 'hơi giống mediator', 'giống mediator thật', 'đúng một nửa', 'đúng một phần', 'không cãi', 'có cơ sở', 'em nhận', 'em đồng ý', 'có phần đúng', 'hai vai', 'thầy đúng một', 'thầy đúng ạ', 'dạ thầy đúng', 'chính xác', 'nhận xét đúng', 'không phủ nhận', 'hai vai trò', 'đóng vai mediator', 'cũng là mediator', 'vai trò mediator', 'vai mediator'], hint: 'Đừng chối phần đúng trong câu hỏi.' },
        { id: 'out', label: 'Nhìn từ NetServer: một giao diện đơn giản trước bốn hệ con', w: 4, any: ['netserver + đơn giản', 'netserver + một lời gọi', 'netserver + một dòng', 'netserver + bốn hệ con', 'netserver + chỉ gọi', 'nhìn từ netserver', 'phía netserver', 'từ bên ngoài', 'nhìn từ ngoài', 'giao diện đơn giản', 'đơn giản hóa', 'tick + peer_left', 'cổng vào', 'đứng từ netserver', 'đứng ở netserver', 'mặt tiền', 'một cửa', 'đối với netserver', 'với netserver', 'thay vì gọi bốn', 'khỏi phải gọi từng', 'khỏi gọi từng', 'đứng trước bốn', 'netserver + quầy', 'netserver + cho gọn', 'mục đích của facade', 'netserver + dễ gọi', 'netserver + vẫn là facade', 'chỗ dễ gọi'], hint: 'Đứng ở phía `NetServer` mà nhìn, class này phục vụ việc gì?' },
        { id: 'dir', label: 'Kết luận: một class đóng hai vai, tùy nhìn từ phía nào. Nói thêm được các bộ phận không biết mình đang hỏi hub thì càng tốt', w: 3, any: ['hai vai', '2 vai', 'tùy + nhìn', 'tùy góc nhìn', 'giữa các bộ phận', 'mấy bộ phận với nhau', 'các bộ phận với nhau', 'giữa các môn', 'giữa bóng rổ', 'còn nhìn từ', 'callable', 'callback', 'không biết hub', 'không biết đó là hub', 'không biết mình đang gọi hub', 'không biết là hub', 'không biết tên hub', 'không biết ai ở phía sau', 'không biết servermatchhub', 'không biết facade', 'không tham chiếu', 'không giữ tham chiếu', 'hàm được gắn', 'hàm được truyền', 'không hề biết hub', 'không hề biết có', 'không biết gì về hub', 'không biết tới hub', 'không biết có hub', 'không có biến', 'được gán từ', 'hàm được gán', 'không phụ thuộc vào hub', 'không phụ thuộc hub'], hint: 'Một class có được đóng hơn một vai không? Mỗi vai là với ai?' },
      ],
      wrong: [{ any: ['hoàn toàn không phải mediator', 'facade thuần túy', 'facade chuẩn 100', 'hub không có gì giống mediator', 'facade không có gì giống mediator', 'hub hoàn toàn là facade', 'đây hoàn toàn là facade', 'dạ nó hoàn toàn là facade'], fix: 'Đừng phủ nhận: `leave_other`, `occupied`, `court_busy` là lời gọi ngược từ hệ con, và PD-115 ghi Mediator. Hãy nhận phần đó rồi chỉ ra góc nhìn Facade.' }],
      model: 'Thầy nói đúng, hub có nét Mediator. Nó giữ luật mỗi người chỉ ở một trận, và các bộ phận có hỏi ngược lại nó. Nhưng nhìn từ NetServer, hub là một giao diện đơn giản đứng trước bốn bộ phận: NetServer gọi một dòng, hub chia việc. Các bộ phận khi hỏi ngược cũng không biết đó là hub. Chúng chỉ giữ một hàm do hub đưa cho, trong Godot gọi là Callable. Vậy một class đóng hai vai: với bên ngoài là Facade, giữa các bộ phận là Mediator.',
      memo: 'Nhìn từ ngoài: Facade. Nhìn giữa các môn: Mediator.',
      follow: [
        { miss: 'dir', q: 'Khi cầu lông nhờ “cho người này rời các trận khác”, nó có biết mình đang gọi hub không?', points: [
          { id: 'no', label: 'Không, nó chỉ biết một Callable do hub gắn vào', w: 10, any: ['callable', 'callback', 'không biết', 'chỉ biết một hàm', 'biến giữ hàm', 'hàm được gắn', 'đâu biết', 'không hề biết', 'không hay biết', 'một cái hàm', 'chỉ cầm', 'không có dòng nào', 'dạ không', 'được gán', 'truyền vào'], hint: 'Hub đưa cho cầu lông thứ gì để gọi?' } ],
          model: 'Không. Hub đưa cho cầu lông một hàm, trong Godot gọi là Callable. Cầu lông chỉ gọi hàm đó, không biết ai ở phía sau.' },
        { q: 'Nếu phải bảo vệ rằng hub là Mediator thì em dựa vào điều gì?', points: [
          { id: 'rule', label: 'Luật loại trừ giữa các môn nằm ở hub', w: 5, any: ['leave_other', 'một trận', 'nhường', 'loại trừ', 'rời bóng rổ', 'rời bida', 'phối hợp giữa', '_playing', 'bỏ trận', 'hai trận', 'một người một', 'một người không', 'cùng lúc', 'giữa các môn', 'rời trận', 'nhả chỗ', 'nhả sân', 'nhả bóng rổ', 'mỗi người chỉ', 'một người chỉ', 'chỉ được ở', 'điều hòa'], hint: 'Điều gì xảy ra với bóng rổ khi vào sân cầu lông?' },
          { id: 'ask', label: 'Hệ con hỏi ngược ra: occupied, court_busy', w: 5, any: ['occupied', 'court_busy', 'hỏi ngược', 'gọi ngược', 'hai chiều', 'callback', 'hỏi hub', 'ngược lên', 'hỏi lên', 'hỏi lại hub', 'gọi lên', 'gọi lại hub'], hint: 'Phòng chờ cần biết gì về các môn khác?' } ],
          model: 'Hai bằng chứng. Một: hub giữ luật mỗi người chỉ ở một trận, nên vào cầu lông thì phải rời bóng rổ và bida. Hai: phòng chờ hỏi ngược hub xem người này có bận không, nên lời gọi đi hai chiều.' },
      ] },
    { id: 'fac-v8', level: 'phan-bien', s: 'refs', q: '`LevelFacade` phơi ra hơn hai mươi biến công khai, ai cũng lấy được `player`, `camera`. Đó là cái túi đựng tham chiếu, chỉ được đặt tên Facade thôi, đúng không?',
      points: [
        { id: 'admit', label: 'Thừa nhận che giấu ít, là biến thể, gần registry', w: 3, any: ['biến thể', 'registry', 'che giấu ít', 'che giấu chưa', 'chưa che', 'không che hết', 'đúng là', 'thừa nhận', 'thầy nói đúng', 'cô nói đúng', 'hạn chế', 'chưa thuần', 'service locator', 'công nhận', 'em nhận', 'em đồng ý', 'có phần đúng', 'đúng một phần', 'đúng một nửa', 'che mỏng', 'che được ít', 'che ít', 'phơi nhiều', 'phơi ra nhiều quá', 'biến tấu', 'che chưa', 'chưa kỹ', 'không phản đối', 'còn lộ', 'lộ nhiều'], hint: 'Báo cáo xếp `LevelFacade` ở mức nào so với `ServerMatchHub`?' },
        { id: 'name', label: 'Không dựa vào tên mà dựa vào hành vi', w: 2, any: ['không dựa vào tên', 'không phải vì tên', 'tên không', 'tên gọi không', 'tên class không', 'không phải do tên', 'dựa vào hành vi', 'xét hành vi', 'dựa trên hành vi', 'ý định', 'không + vì cái tên', 'không phải do cái tên', 'không nhìn vào tên', 'không nhìn tên', 'việc nó làm', 'nó làm được gì', 'không căn cứ vào tên', 'không quan trọng tên', 'vào hành vi', 'nhìn hành vi', 'xem hành vi'], hint: 'Tên class có phải là bằng chứng của pattern không?' },
        { id: 'ops', label: 'Có thao tác mức cao thật: place_player, exit_to, people', w: 3, any: ['place_player', 'exit_to', 'people', 'đặt người chơi', 'đặt nhân vật', 'tìm cửa', 'thao tác mức cao', 'phương thức mức cao', 'đưa nhân vật', 'đưa người chơi', 'chuỗi thao tác', 'gộp nhiều bước'], hint: 'Class này có phương thức nào gộp nhiều bước không?' },
        { id: 'gain', label: 'Lợi ích thật: bên ngoài không phụ thuộc đường dẫn node của màn', w: 2, any: ['đường dẫn', 'node path', 'cấu trúc scene', 'cây node', 'cấu trúc bên trong', 'một điểm truy cập', 'một cửa', 'một cổng', 'đổi màn', 'sửa một chỗ', 'node nào', 'không phải nhớ', 'cấu trúc màn', 'cấu trúc map', 'đổi map', 'đổi level', 'node nằm', 'node ở đâu', 'bố cục scene', 'scene thay đổi', 'cấu trúc của scene', 'chỉ cần gán lại'], hint: 'Nếu đổi tên node trong scene thì ai phải sửa?' },
      ],
      wrong: [{ any: ['vì tên là levelfacade', 'vì tên nó là facade', 'vì có chữ facade', 'tên là facade nên'], fix: 'Tên không chứng minh pattern. Chính nhóm đã loại `PlayerProxy` dù có chữ Proxy.' }],
      model: 'Thầy nói đúng một phần: LevelFacade che giấu ít, nên báo cáo chỉ xếp nó là biến thể, và em thấy nó khá gần một registry. Nhóm không dựa vào tên mà dựa vào hành vi. Nó có thao tác mức cao: place_player lo đứng dậy khỏi ghế, đặt vị trí, dừng và quay mặt; exit_to tìm cửa dẫn tới một màn. Lợi ích thật là bên ngoài không phụ thuộc đường dẫn node của từng màn. Nếu cần ví dụ Facade rõ hơn, em xin dùng ServerMatchHub.',
      memo: 'Nhận là biến thể, chỉ vào place_player().',
      follow: [
        { miss: 'ops', q: 'Kể một phương thức của `LevelFacade` gộp nhiều bước, và nó gộp những gì?', points: [
          { id: 'name', label: 'place_player() (hoặc exit_to())', w: 4, any: ['place_player', 'exit_to', 'đặt người chơi', 'đặt nhân vật'], hint: '`LevelHost` gọi gì sau khi đổi màn?' },
          { id: 'steps', label: 'Nêu được các bước bên trong', w: 6, any: ['đứng dậy', 'ghế', 'vị trí', 'dừng lại', 'dừng chuyển động', 'vận tốc', 'quay mặt', 'hướng mặt', 'đúng hướng', 'nội suy', 'leads_to', 'tìm cửa', 'cửa dẫn', 'xoay mặt'], hint: 'Nhân vật có thể đang ngồi, đang chạy. Cần xử lý gì?' } ],
          model: 'Phương thức place_player: tìm điểm đặt, cho nhân vật đứng dậy khỏi ghế, đặt vị trí, xóa nội suy, đưa vận tốc về 0 và quay mặt đúng hướng.' },
        { q: 'Muốn `LevelFacade` che giấu tốt hơn thì em sẽ làm gì, và có đáng không?', points: [
          { id: 'how', label: 'Thay tham chiếu công khai bằng phương thức theo nhu cầu', w: 6, any: ['phương thức', 'ẩn bớt', 'ẩn biến', 'ẩn các', 'giấu bớt', 'giấu biến', 'giấu các', 'private', 'bớt biến', 'giảm biến', 'bớt tham chiếu', 'giảm tham chiếu', 'chia nhỏ', 'tách', 'giấu', 'ẩn đi', 'hàm làm việc', 'viết hàm', 'che bớt', 'đóng gói', 'hạn chế truy cập', 'riêng tư', 'không để công khai'], hint: 'Nơi gọi thật sự cần cả đối tượng `camera` hay chỉ cần một việc?' },
          { id: 'cost', label: 'Đánh đổi: nhiều hàm chuyển tiếp, chưa chắc đáng', w: 4, any: ['chuyển tiếp', 'nhiều hàm', 'nhiều phương thức', 'phức tạp', 'đánh đổi', 'chưa đáng', 'không đáng', 'chưa cần', 'wrapper', 'dài dòng', 'bõ công', 'cả đống hàm', 'đống hàm', 'hàm một dòng', 'gọi tiếp xuống', 'chỉ để gọi', 'mất công', 'dài thêm', 'không bõ', 'tốn công', 'không cần thiết', 'tùy trường hợp', 'thêm code', 'nhiều code'], hint: 'Head First trang 267 nêu nhược điểm nào của Least Knowledge?' } ],
          model: 'Em sẽ ẩn bớt tham chiếu và thay bằng phương thức theo việc nơi gọi cần. Đổi lại phải viết nhiều hàm chuyển tiếp, nên chỉ làm với chỗ bị dùng ở nhiều nơi.' },
      ] },
  ],

  cheat: {
    say: 'Máy chủ có bốn bộ phận (hệ con) quản lý trận: bóng rổ, cầu lông, bida, phòng chờ chung. Có người rời phòng thì `NetServer` (Client) chỉ gọi `ServerMatchHub` (Facade) một dòng. Hub báo lại cho cả bốn.',
    keys: ['`tick()`, `playing()`, `bind_room()`, `member_ready()`, `peer_left()`', '`peer_left()`: ngoài một dòng, trong bốn kiểu gọi', '`LevelFacade.place_player()`: Facade biến thể ở client'],
    admit: '`NetServer` còn chạm thẳng hệ con; hub có nét Mediator; `LevelFacade` che giấu ít.',
    trap: '“Đây là Mediator chứ?” → “Có một phần, vì các bộ phận hỏi nhau qua hub. Nhưng `NetServer` gọi hub chỉ để khỏi gọi từng bộ phận. Với nó, hub là Facade.”',
  },
};
