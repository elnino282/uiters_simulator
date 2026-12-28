const P = 'game/scripts/gameplay/';
const MC = P + 'mode_controller.gd';
const GR = P + 'gameplay_root.gd';
const LL = P + 'level_links.gd';
const PW = 'game/scripts/minigames/piano/piano_wiring.gd';

export default {
  id: 'state',
  name: 'State',
  group: 'Behavioral',
  level: 'Biến thể',
  report: '7.2.8',
  where: 'Chế độ điều khiển của người chơi',
  allow: ['FISHING', 'ConcreteState', 'GoF', 'EnterFishing'],
  one: 'Một object phản ứng khác nhau tùy trạng thái. Mỗi trạng thái là một class, theo chung một interface. Object giữ trạng thái hiện tại và nhờ nó xử lý.',
  ask: 'Cùng một lời gọi, sao lúc này làm thế này, lúc khác làm thế khác?',

  snippets: {
    enumMode: { file: MC, start: 7, end: 12, has: 'MINIGAME (PD-044', title: 'ModeController: sáu giá trị enum và biến giữ chế độ hiện tại' },
    request: { file: MC, start: 23, end: 32, has: 'Enters `mode` from EXPLORE', title: 'ModeController.request(): xin quyền điều khiển' },
    release: { file: MC, start: 35, end: 40, has: 'Returns to EXPLORE', title: 'ModeController.release(): trả quyền điều khiển' },
    apply: { file: GR, start: 329, end: 348, has: 'func _on_mode_changed', title: 'GameplayRoot._on_mode_changed(): áp dụng chế độ mới' },
    lock: { file: GR, start: 316, end: 320, has: 'func set_transition_locked', title: 'set_transition_locked(): biến cờ còn nằm ngoài enum' },
    overlay: { file: LL, start: 25, end: 38, has: 'An overlay that opens itself', title: 'LevelLinks: gắn bản đồ và biển báo với một chế độ' },
    piano: { file: PW, start: 131, end: 145, has: 'Opens the song list', title: 'PianoWiring: open() xin chế độ, close() trả lại' },
    audio: { file: 'game/scripts/audio/campus_audio.gd', start: 363, end: 369, has: 'func _situation_now', title: 'CampusAudio: một chỗ khác cũng rẽ nhánh theo chế độ' },
    conn: { file: 'game/scripts/main/connection_wiring.gd', start: 89, end: 93, has: 'func _open', title: 'ConnectionWiring: tự nhớ mình có giữ MENU không' },
    npc: { file: 'game/scripts/npc/npc.gd', start: 102, end: 118, has: 'func _on_interacted', title: 'NPC: máy trạng thái hai giá trị IDLE và TALKING' },
  },

  stage1: {
    problem: {
      story: 'Bạn viết phần mềm cho máy giặt. Bấm nút Start: máy đang rảnh thì chạy, đang giặt thì tạm dừng, đang tạm dừng thì chạy tiếp. Kéo cửa: đang giặt thì máy kêu bíp và giữ khóa, còn lại thì mở. Cùng một nút, phản ứng khác nhau.',
      pains: [
        'Phương thức nào cũng phải hỏi lại “máy đang ở trạng thái nào” bằng một chuỗi `if`.',
        'Thêm trạng thái “đang sấy” thì phải mở từng phương thức ra sửa. Quên `openDoor()` là cửa mở giữa lúc sấy.',
        'Muốn biết lúc đang giặt máy làm gì, phải đọc hết mọi phương thức.',
        'Các dòng đổi trạng thái `state = …` nằm lẫn trong đống `if`. Khó thấy máy đi từ trạng thái nào sang trạng thái nào.',
      ],
      before: `class Washer {
  static final int IDLE = 0, RUNNING = 1, PAUSED = 2;
  int state = IDLE;

  void pressStart() {
    if (state == IDLE) state = RUNNING;
    else if (state == RUNNING) state = PAUSED;
    else state = RUNNING;
  }
  void openDoor() {
    if (state == RUNNING) beep();
    else unlock();
  }
  // thêm DRYING? sửa lại từng hàm
}`,
    },
    idea: [
      'Tìm phần hay thay đổi. Ở đây đó là **cách phản ứng trong từng trạng thái**.',
      'Viết interface `WashState`. Nó liệt kê mọi hành động mà máy phải phản ứng: bấm nút, kéo cửa.',
      'Mỗi trạng thái là một class. Class đó trả lời câu hỏi “ở trạng thái này thì làm gì?”.',
      '`Washer` giữ một object trạng thái và gọi object đó trả lời giúp. Việc nhờ này gọi là **ủy quyền**.',
      'Chuyển trạng thái nghĩa là `Washer` đổi sang giữ một object trạng thái khác.',
    ],
    analogy: {
      text: 'Cùng là bạn, cùng một tin nhắn “đi ăn không?”. Đang ngủ thì không trả lời, đang thi thì tắt máy, đang rảnh thì đi liền. Người gửi không cần hỏi bạn đang ở trạng thái nào.',
      map: [['Bạn', 'Context'], ['Cách phản ứng với tin nhắn', 'interface State'], ['Đang ngủ, đang thi, đang rảnh', 'ConcreteState'], ['Hết giờ thi thì thành rảnh', 'phép chuyển (transition)']],
    },
    after: `interface WashState {
  void pressStart(Washer w);
  void openDoor(Washer w);
}
class Idle implements WashState {
  public void pressStart(Washer w) { w.setState(w.running); }
  public void openDoor(Washer w)   { w.unlock(); }
}
class Running implements WashState {
  public void pressStart(Washer w) { w.setState(w.paused); }
  public void openDoor(Washer w)   { w.beep(); }
}   // Paused viết tương tự

class Washer {                          // Context
  final WashState idle = new Idle(), running = new Running(),
                  paused = new Paused();
  private WashState state = idle;
  void setState(WashState s) { state = s; }
  void pressStart() { state.pressStart(this); }  // ủy quyền
  void openDoor()   { state.openDoor(this); }
  void unlock() { /* mở khóa cửa */ }
  void beep()   { /* kêu bíp */ }
}`,
    afterNote: 'Muốn thêm `Drying`, bạn viết một class mới, rồi sửa trạng thái nào dẫn tới nó. `pressStart()` và `openDoor()` của `Washer` giữ nguyên. Bản đầy đủ hơn ở dưới tạo sẵn các object trạng thái để dùng lại. Ở bản đó, bạn còn phải thêm một thuộc tính trong `Washer`.',
    uml: {
      nodes: [
        { id: 'ctx', kind: 'class', role: 'Context', name: 'Washer', members: ['- state: WashState', '+ setState(s)', '+ pressStart()', '+ openDoor()'], x: 0, y: 0, tip: 'Cái máy giặt. Nó giữ một object trạng thái và chuyển mọi lời gọi cho object đó. Trong máy không còn câu if nào hỏi trạng thái.' },
        { id: 'st', kind: 'interface', role: 'State', name: 'WashState', members: ['+ pressStart(w)', '+ openDoor(w)'], x: 2, y: 0, tip: 'Mẫu chung của mọi trạng thái. Trạng thái nào cũng phải trả lời: bấm Start thì sao, kéo cửa thì sao.' },
        { id: 'a', kind: 'class', role: 'ConcreteState', name: 'Idle', members: ['+ pressStart(w)', '+ openDoor(w)'], x: 1, y: 1, tip: 'Máy đang nghỉ. Bấm Start thì chuyển sang giặt, kéo cửa thì mở.' },
        { id: 'b', kind: 'class', role: 'ConcreteState', name: 'Running', members: ['+ pressStart(w)', '+ openDoor(w)'], x: 2, y: 1, tip: 'Máy đang giặt. Bấm Start thì tạm dừng, kéo cửa thì kêu bíp và không mở.' },
        { id: 'c', kind: 'class', role: 'ConcreteState', name: 'Paused', members: ['+ pressStart(w)', '+ openDoor(w)'], x: 3, y: 1, tip: 'Máy đang tạm dừng. Bấm Start thì giặt tiếp, kéo cửa thì mở.' },
      ],
      edges: [
        { from: 'ctx', to: 'st', kind: 'aggregate', label: 'state', tip: 'Hình thoi nằm ở Washer: máy giữ một trạng thái (HAS-A). Chuyển trạng thái là đổi object đang giữ ở đây.' },
        { from: 'a', to: 'st', kind: 'realize', label: '', tip: 'Idle implements WashState. Nhờ vậy Washer gọi nó qua kiểu chung, giống như gọi mọi trạng thái khác.' },
        { from: 'b', to: 'st', kind: 'realize', label: '', tip: 'Running implements WashState.' },
        { from: 'c', to: 'st', kind: 'realize', label: '', tip: 'Paused implements WashState.' },
        { from: 'a', to: 'ctx', kind: 'depend', label: 'setState()', tip: 'Trạng thái gọi ngược lại máy để đổi sang trạng thái kế tiếp. Running và Paused cũng làm vậy, sơ đồ chỉ vẽ một mũi tên cho gọn. Strategy thường không có mũi tên này.' },
      ],
    },
    seq: {
      title: 'Bấm Start, kéo cửa, rồi bấm Start lần nữa',
      actors: [{ id: 'u', name: 'Người dùng' }, { id: 'w', name: 'Washer' }, { id: 'i', name: 'Idle' }, { id: 'r', name: 'Running' }],
      steps: [
        { from: 'u', to: 'w', msg: 'pressStart()', text: 'Người dùng bấm nút trên máy. Họ không biết bên trong có các class trạng thái.' },
        { from: 'w', to: 'i', msg: 'pressStart(this)', text: 'Máy đang nghỉ, tức là đang giữ Idle. Máy chuyển lời gọi cho Idle.' },
        { from: 'i', to: 'w', msg: 'setState(new Running())', text: 'Idle bảo máy đổi sang Running. Ở ví dụ này, trạng thái hiện tại quyết định trạng thái kế tiếp.' },
        { from: 'u', to: 'w', msg: 'openDoor()', text: 'Người dùng kéo cửa khi máy đang giặt.' },
        { from: 'w', to: 'r', msg: 'openDoor(this)', text: 'Máy chuyển lời gọi cho object đang giữ. Bây giờ đó là Running, nên máy kêu bíp và không mở.' },
        { from: 'u', to: 'w', msg: 'pressStart()', text: 'Người dùng bấm lại đúng nút lúc đầu.' },
        { from: 'w', to: 'r', msg: 'pressStart(this)', text: 'Vẫn dòng code cũ trong Washer, nhưng lần này Running nhận lời gọi.' },
        { from: 'r', to: 'w', msg: 'setState(new Paused())', text: 'Running bảo máy tạm dừng. Cùng một nút, lần đầu máy chạy, lần này máy dừng.' },
      ],
    },
    principles: [
      ['Tách phần thay đổi', 'Hành vi theo trạng thái được đóng gói vào từng class.'],
      ['Single Responsibility', 'Mỗi class chỉ lo một trạng thái, sửa nó ít khi ảnh hưởng trạng thái khác.'],
      ['Composition và đa hình', 'Context ủy quyền qua `WashState`, không hỏi “tôi đang ở trạng thái nào”.'],
      ['Open/Closed, mức tương đối', 'Thêm trạng thái bằng class mới, nhưng vẫn sửa vài phép chuyển.'],
    ],
    pros: ['Muốn biết một trạng thái làm gì, chỉ cần đọc một class.', 'Không còn chuỗi `if` hỏi trạng thái lặp lại ở nhiều phương thức.', 'Lúc nào chuyển trạng thái được viết rõ thành lời gọi `setState(…)`.'],
    cons: ['Mỗi trạng thái thêm một class, nên nhiều file hơn.', 'Nếu các trạng thái tự chuyển sang nhau, chúng phải biết nhau. Muốn thấy toàn bộ đường đi thì phải mở nhiều class.', 'Thêm một hành động mới, ví dụ nút Hẹn giờ, thì phải sửa interface và mọi trạng thái.'],
    avoid: 'Khi chỉ có vài trạng thái, ít hành động và hiếm khi thêm mới. Lúc đó một `enum` (danh sách tên cố định) với vài câu `if` ngắn hơn và dễ đọc hơn.',
    recall: [
      ['Cùng một nút Start, sao lần đầu máy chạy, lần sau máy lại dừng? Cái gì đã đổi?', 'Cái nút không đổi. Lần đầu máy cài thẻ Đang nghỉ, lần sau máy cài thẻ Đang giặt, nên câu trả lời khác. Nói theo pattern: Context đã đổi sang giữ một object trạng thái khác.'],
      ['Đèn giao thông đổi xanh, vàng, đỏ. Khách chọn trả tiền mặt hay quét mã. Cái nào giống State, cái nào giống Strategy?', 'Đèn giao thông giống State: có luật hết xanh thì sang vàng, hết vàng thì sang đỏ. Cách trả tiền giống Strategy: khách chọn một cách, các cách không tự đổi sang nhau.'],
    ],
    feynman: {
      q: 'Giải thích State cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng máy giặt). Nói rõ: hành động nào giữ nguyên, kết quả khác nhau ra sao, và khi nào thì chuyển trạng thái.',
      points: [
        { id: 'same', label: 'Cùng một hành động nhưng kết quả khác nhau', w: 4, any: ['cùng một nút', 'cùng nút', 'cùng một hành động', 'cùng hành động', 'cùng một thao tác', 'phản ứng khác', 'kết quả khác', 'hành vi khác', 'làm việc khác', 'cư xử khác', 'cũng nút đó', 'vẫn nút đó', 'xử lý khác'], hint: 'Chọn một thao tác và cho nó hai kết quả khác nhau.' },
        { id: 'st', label: 'Khác nhau vì đang ở trạng thái khác', w: 3, any: ['trạng thái', 'chế độ', 'tình trạng', 'đang khóa', 'state', 'lúc đang', 'khi đang'], hint: 'Điều gì làm kết quả khác đi?' },
        { id: 'tr', label: 'Có lúc chuyển từ trạng thái này sang trạng thái khác', w: 3, any: ['chuyển sang', 'chuyển thành', 'đổi sang', 'trở thành', 'trở về', 'quay về', 'chuyển trạng thái', 'thì thành', 'sang trạng thái', 'chuyển qua', 'trở lại'], hint: 'Sự kiện nào đưa nó sang trạng thái khác?' },
      ],
      model: 'Nút nguồn điện thoại: máy đang tắt màn hình thì bấm vào sẽ sáng, đang sáng thì bấm vào sẽ tắt. Cùng một nút nhưng kết quả khác nhau vì máy đang ở trạng thái khác nhau. Mỗi lần bấm, máy lại chuyển sang trạng thái kia, và mỗi trạng thái tự biết phải làm gì.',
    },
    cite: [
      { hf: 396, key: 'add a new conditional', note: 'thêm trạng thái phải sửa mọi hàm' },
      { hf: 398, key: 'State class for every state', note: 'mỗi trạng thái một class' },
      { hf: 410, key: 'alter its behavior when its internal state changes', note: 'định nghĩa State' },
      { hf: 411, key: 'differ in their intent', note: 'State và Strategy khác ý định' },
      { hf: 412, key: 'decide on the flow of state transitions', note: 'Context hay trạng thái quyết định chuyển' },
      { hf: 423, key: 'Unlike a procedural state machine', note: 'khác với máy trạng thái viết bằng điều kiện' },
    ],
  },

  stage2: {
    image: { file: 'menu.webp', alt: 'Menu Thẻ SV đang mở, che phần lớn khuôn viên trường phía sau', cap: 'Menu Thẻ SV đang mở: chế độ là MENU, nhân vật phía sau bị khóa di chuyển.' },
    feature: 'Khi nói chuyện, mở bản đồ, mở menu hoặc chơi minigame, nhân vật phải đứng yên và phím E không được kích hoạt gì khác. Hai màn hình khác loại cũng không được chồng lên nhau. `ModeController` giữ đúng **một** chế độ tại mỗi thời điểm; chỉ `EXPLORE` cho đi lại và tương tác.',
    why: 'Phản ứng của game với cùng một phím phụ thuộc vào “đang ở chế độ nào”: đúng bài toán của State. Nhưng các chế độ chủ yếu chỉ khác nhau ở việc bật hay tắt điều khiển, nên nhóm dùng `enum` thay cho sáu class. Quyết định PD-033 cũng loại phương án mỗi màn hình tự khóa người chơi.',
    roles: [
      { role: 'Context', cls: 'ModeController', file: MC, duty: 'Nhớ chế độ hiện tại trong biến `_mode`. Đồng ý hoặc từ chối khi có nơi xin đổi. Đổi xong thì báo bằng signal `mode_changed`.' },
      { role: 'State (thay bằng enum)', cls: 'enum Mode', file: MC, duty: 'Sáu cái tên: `EXPLORE`, `DIALOGUE`, `MAP`, `PHOTO`, `MENU`, `MINIGAME`. Chỉ là tên, không có phương thức nào.' },
      { role: 'Nơi áp dụng hành vi', cls: 'GameplayRoot', file: GR, duty: 'Nghe `mode_changed`. Sau đó cho nhân vật đi hoặc đứng yên, bật hoặc tắt phím E và mũi tên chỉ đường.' },
      { role: 'Nơi yêu cầu', cls: 'PianoWiring', file: PW, duty: 'Wiring là class nối một minigame với phần còn lại của game. Nó gọi `request()` khi mở và `release()` khi đóng. Các minigame khác làm tương tự.' },
      { role: 'Nơi yêu cầu', cls: 'LevelLinks', file: LL, duty: 'Bản đồ hiện thì xin chế độ `MAP`, ẩn thì trả lại. Khung đọc biển báo cũng vậy, với chế độ `MENU`.' },
    ],
    uml: {
      nodes: [
        { id: 'pi', kind: 'class', role: 'Nơi yêu cầu', name: 'PianoWiring', file: PW, members: ['+ modes', '+ open(place): bool', '+ close()'], x: 0, y: 0, tip: 'Phần nối piano với game. Nó xin chế độ MINIGAME trước khi hiện màn hình. Bị từ chối thì không mở.' },
        { id: 'll', kind: 'class', role: 'Nơi yêu cầu', name: 'LevelLinks', file: LL, members: ['+ bind_overlay()', '+ hold_while_open()'], x: 0, y: 1, tip: 'Bản đồ tự hiện khi bấm M. LevelLinks xin chế độ giúp nó. Bị từ chối thì ẩn bản đồ đi.' },
        { id: 'mc', kind: 'class', role: 'Context', name: 'ModeController', file: MC, members: ['- _mode: Mode', '+ request(mode): bool', '+ release(mode)', '+ is_exploring(): bool', 'signal mode_changed'], x: 1, y: 0, tip: 'Giống cái máy giặt: nơi nhớ trạng thái hiện tại. Chỗ khác chỉ được xin. Có cho đổi hay không là do class này quyết định.' },
        { id: 'en', kind: 'enum', role: 'Thay cho State', name: 'Mode', file: MC, members: ['EXPLORE', 'DIALOGUE, MAP', 'PHOTO, MENU', 'MINIGAME'], x: 3, y: 0, tip: 'Chỉ là danh sách tên, không có phương thức. State chuẩn sẽ có một interface chung và một class cho mỗi tên ở đây.' },
        { id: 'gr', kind: 'class', role: 'Áp dụng hành vi', name: 'GameplayRoot', file: GR, members: ['+ modes', '- _on_mode_changed()', '- _transition_locked'], x: 1, y: 1, tip: 'Cách phản ứng của từng chế độ được viết ở đây, bằng các câu điều kiện. State chuẩn sẽ để phần này trong class của từng trạng thái.' },
        { id: 'pl', kind: 'class', role: 'Bị ảnh hưởng', name: 'Player', file: 'game/scripts/player/player.gd', members: ['+ controls_enabled', '+ set_controls_enabled()'], x: 1, y: 2, tip: 'Nhân vật của người chơi. Nó không biết có những chế độ nào, chỉ được bảo nghe phím hay không.' },
        { id: 'de', kind: 'class', role: 'Bị ảnh hưởng', name: 'InteractionDetector', file: 'game/scripts/interaction/interaction_detector.gd', members: ['+ enabled'], x: 2, y: 2, tip: 'Bộ dò tìm người và đồ vật ở gần để tương tác. Tắt nó thì bấm E không có gì xảy ra.' },
      ],
      edges: [
        { from: 'pi', to: 'mc', kind: 'assoc', label: 'request', tip: 'Xin MINIGAME khi mở, trả lại khi đóng.' },
        { from: 'll', to: 'mc', kind: 'depend', label: '', tip: 'Mũi tên nét đứt: chỉ dùng tạm. LevelLinks nhận ModeController qua tham số, rồi gọi request() và release() của nó. LevelLinks không giữ nó làm thuộc tính.' },
        { from: 'mc', to: 'en', kind: 'assoc', label: '_mode', tip: 'Biến này giữ một cái tên trong enum. Ở State chuẩn, nó sẽ giữ một object trạng thái. Đây là chỗ khác quan trọng nhất.' },
        { from: 'gr', to: 'mc', kind: 'compose', label: 'modes', tip: 'Hình thoi đặc: GameplayRoot tự tạo ra ModeController. Nó cũng nghe signal mode_changed.' },
        { from: 'gr', to: 'en', kind: 'depend', label: 'so sánh', tip: 'Ở đây vẫn còn các phép so sánh mode == … State chuẩn sẽ thay chúng bằng đa hình.' },
        { from: 'gr', to: 'pl', kind: 'assoc', label: '', tip: 'Gọi set_controls_enabled(exploring): đang EXPLORE thì nhân vật nghe phím, không thì đứng yên.' },
        { from: 'gr', to: 'de', kind: 'assoc', label: '', tip: 'Gán detector.enabled = exploring: chỉ khi EXPLORE thì phím E mới có tác dụng.' },
      ],
    },
    seq: {
      title: 'Mở piano, rồi đóng lại',
      actors: [{ id: 'p', name: 'PianoWiring' }, { id: 'm', name: 'ModeController' }, { id: 'g', name: 'GameplayRoot' }, { id: 'pl', name: 'Player' }, { id: 'd', name: 'InteractionDetector' }],
      steps: [
        { from: 'p', to: 'm', msg: 'request(MINIGAME)', text: 'Người chơi mở piano. Trước khi hiện danh sách bài, PianoWiring phải xin chế độ MINIGAME.', code: { s: 'piano', a: 133, b: 134 } },
        { from: 'm', to: 'm', msg: '_mode = MINIGAME', text: 'Đang ở EXPLORE nên được đồng ý. Nếu đang hội thoại hay mở menu thì hàm trả về false ngay.', code: { s: 'request', a: 26, b: 30 } },
        { from: 'm', to: 'g', msg: 'mode_changed(MINIGAME)', text: 'ModeController rung chuông báo chế độ đã đổi. Nó không biết ai đang nghe.', code: { s: 'request', a: 31, b: 31 } },
        { from: 'g', to: 'pl', msg: 'set_controls_enabled(false)', text: 'Không còn ở EXPLORE nên biến exploring là false. Nhân vật ngừng nghe phím và đứng yên.', code: { s: 'apply', a: 340, b: 340 } },
        { from: 'g', to: 'd', msg: 'enabled = false', text: 'Bộ dò cũng tắt, nên bấm E không mở thêm hội thoại nào.', code: { s: 'apply', a: 341, b: 341 } },
        { from: 'm', to: 'p', msg: 'true', ret: true, text: 'request() trả về true, nghĩa là xin được. Lúc này PianoWiring mới hiện màn hình.', code: { s: 'request', a: 32, b: 32 } },
        { from: 'p', to: 'm', msg: 'release(MINIGAME)', text: 'Người chơi thoát piano. PianoWiring trả lại chế độ, và game quay về EXPLORE.', code: { s: 'piano', a: 143, b: 144 } },
        { from: 'm', to: 'g', msg: 'mode_changed(EXPLORE)', text: 'Chuông rung lần nữa. Vẫn hàm _on_mode_changed chạy, lần này nhân vật được đi lại.', code: { s: 'release', a: 39, b: 40 } },
      ],
    },
    walk: [
      { s: 'enumMode', text: 'Game nhớ trạng thái bằng một cái tên trong biến `_mode`. Không có class ExploreState hay MenuState nào.', notes: [] },
      { s: 'request', text: 'Toàn bộ luật xin chế độ nằm trong vài dòng. Xin đúng chế độ đang có thì được. Xin chế độ khác thì phải đang ở `EXPLORE`.', notes: [{ line: 28, has: '_mode != Mode.EXPLORE', t: 'Đang ở chế độ khác `EXPLORE` thì từ chối. Vì vậy không đi thẳng từ `MENU` sang `MAP` được, phải về `EXPLORE` trước.' }] },
      { s: 'apply', text: 'Chế độ nào thì game phản ứng ra sao được viết ở đây. Gần như mọi dòng chỉ hỏi một câu: “có đang `EXPLORE` không?”.', notes: [
        { line: 333, has: 'Mode.DIALOGUE', t: 'Dòng riêng cho hội thoại: thông báo ngắn được giữ lại, nói chuyện xong mới hiện.' },
        { line: 346, has: 'Mode.MAP', t: 'Dòng riêng cho bản đồ: đang mở thì nó vẫn nhận phím, để người chơi bấm phím đóng nó lại.' },
      ] },
      { s: 'overlay', text: 'Bản đồ hiện lên rồi mới xin `MAP`. Bị từ chối thì ẩn ngay. Lúc ẩn, nó vẫn gọi `release(MAP)` dù chưa xin được. `release()` thấy `MAP` không phải chế độ hiện tại nên bỏ qua.', notes: [] },
    ],
    benefits: [
      'Các màn hình khác chế độ không thể cùng giành điều khiển.',
      'Thêm minigame chỉ cần `request()` khi mở và `release()` khi đóng, không tự khóa nhân vật.',
      'Luật chuyển chưa tới hai chục dòng, có bộ kiểm thử riêng, chạy không cần dựng màn chơi.',
    ],
    without: 'Mỗi màn hình tự gọi `set_controls_enabled()`. Khi hai màn hình chồng nhau, cái đóng trước bật lại điều khiển, và nhân vật đi lại được bên dưới cái còn mở. Dùng bốn biến `bool` thì có 16 tổ hợp, trong đó chỉ năm tổ hợp hợp lệ.',
    withoutCode: `# Phác họa, KHÔNG có trong game
var in_dialogue := false
var map_open := false
var menu_open := false
var in_minigame := false

func close_map() -> void:
	map_open = false
	# quên xét menu_open: nhân vật đi được dưới menu
	player.set_controls_enabled(true)`,
    limits: [
      'Không có interface State, không có class cho từng chế độ, không có đa hình. Theo GoF, đây là máy trạng thái bằng enum.',
      'Hành vi theo chế độ rải ở nhiều nơi: `GameplayRoot`, `CampusAudio`, `GameShell`, `MinigamesWiring` đều tự xét chế độ.',
      'Vẫn còn cờ `_transition_locked` nằm ngoài `ModeController`, dùng lúc chuyển màn chơi.',
      '`release()` so theo **giá trị** chế độ, không biết ai đang giữ. Hai màn hình cùng dùng `MENU` thì mỗi bên phải tự nhớ, như `_holds_menu`.',
    ],
    drift: [
      { t: '`mode_controller.gd` không đổi so với commit của báo cáo. `_on_mode_changed()` cũng giữ nguyên thân hàm, chỉ dời xuống: báo cáo trích dòng 326–328 và 337–339, nay là 329–331 và 340–342.', s: 'apply' },
      { t: 'Báo cáo viết: chế độ khác đang giữ thì trả về false. Còn thiếu một trường hợp: xin lại **đúng chế độ đang giữ** thì trả về true và không phát signal. Vì vậy câu “hai giao diện không thể cùng giành điều khiển” chỉ đúng khi chúng dùng hai chế độ khác nhau.', s: 'request' },
      { t: 'Báo cáo nói có sáu trạng thái. Enum có đủ sáu, nhưng không chỗ nào trong code gọi `request()` với `PHOTO`, kể cả ở commit của báo cáo. Thực tế chỉ năm chế độ được dùng.', s: 'enumMode' },
      { t: 'Bảng vai trò chỉ ghi `GameplayRoot` là nơi áp dụng hành vi. Các class khác cũng phản ứng theo chế độ, ví dụ `CampusAudio` chọn tình huống âm thanh.', s: 'audio' },
    ],
    recall: [
      ['Bạn đang nói chuyện với một người trong trường và muốn mở bản đồ. Game có cho không? Vì sao?', 'Không. Mỗi lúc game chỉ ở một chế độ, và chỉ từ chế độ đi lại mới vào được chế độ khác. Phải nói chuyện xong đã.'],
      ['Vì sao nhóm chỉ gọi phần này là biến thể của State?', 'Vì mỗi chế độ chỉ là một cái tên trong danh sách, không có class riêng. Phản ứng của từng chế độ chủ yếu nằm trong các câu điều kiện ở `GameplayRoot`.'],
    ],
    cite: [{ rp: '7.2.8', note: 'State trong đồ án' }, { rp: '7.3.3', note: 'State dạng lớp là hướng tiềm năng, chưa làm' }, { s: 'request' }, { s: 'release' }, { s: 'apply' }, { s: 'overlay' }, { s: 'lock' }, { s: 'conn' }, { s: 'npc' }],
  },

  quiz: [
    { id: 'sta-q1', stage: 1, level: 1, core: true, q: 'Dấu hiệu nào cho thấy nên nghĩ tới State?', options: [
      { t: 'Có nhiều công thức cho cùng một việc và người gọi tự chọn một công thức', why: 'Đó là Strategy: bên ngoài chọn thuật toán.' },
      { t: 'Cùng một thao tác mà kết quả tùy trạng thái, nên hàm nào cũng phải hỏi trạng thái', ok: true, why: 'Đúng: phản ứng của mỗi trạng thái đang nằm rải ở khắp các hàm. State gom chúng lại.' },
      { t: 'Cần chụp lại dữ liệu của đối tượng để sau này khôi phục đúng như cũ', why: 'Đó là Memento. Tên có chữ “trạng thái” nhưng mục đích khác.' },
      { t: 'Một đối tượng thay đổi thì nhiều đối tượng khác phải được báo ngay', why: 'Đó là Observer.' } ] },
    { id: 'sta-q2', stage: 1, level: 1, core: true, q: 'Trong State chuẩn, “chuyển trạng thái” cụ thể là làm gì?', options: [
      { t: 'Ghi một cái tên mới vào biến trạng thái của Context', why: 'Đó là cách dùng enum. Biến chỉ giữ một cái tên, không giữ object biết phản ứng.' },
      { t: 'Tạo một Context mới thuộc class con tương ứng', why: 'Context vẫn là đối tượng cũ. Nó chỉ trông như đã đổi class.' },
      { t: 'Cho Context đổi sang giữ một object trạng thái khác', ok: true, why: 'Đúng: giống máy giặt đổi thẻ. Máy vẫn hỏi như cũ nhưng thẻ khác trả lời.' },
      { t: 'Gửi thông báo cho mọi đối tượng đang theo dõi Context', why: 'Có thể làm thêm, nhưng đó là việc của Observer.' } ] },
    { id: 'sta-q3', stage: 1, level: 2, q: 'Khác biệt cốt lõi giữa State của GoF và máy trạng thái bằng enum là gì?', options: [
      { t: 'State đổi trạng thái lúc chạy được, còn enum thì cố định lúc biên dịch', why: 'Biến kiểu enum vẫn đổi giá trị lúc chạy bình thường.' },
      { t: 'State bắt buộc trạng thái tự chuyển, còn enum để Context quyết định', why: 'State chuẩn vẫn cho phép Context quyết định phép chuyển.' },
      { t: 'State chỉ dùng được với ngôn ngữ có interface, enum thì không cần', why: 'Class cha cũng đóng được vai State.' },
      { t: 'State đặt hành vi trong class của từng trạng thái, enum để nó trong câu điều kiện', ok: true, why: 'Đúng: đây là điểm phải nói được khi bảo vệ đồ án.' } ] },
    { id: 'sta-q11', stage: 1, level: 2, core: true, q: 'Tình huống nào giống State, không phải Strategy?', options: [
      { t: 'Đơn hàng duyệt xong thì sang đang giao, giao xong thì sang hoàn tất', ok: true, why: 'Đúng: có luật đi từ trạng thái này sang trạng thái kế tiếp.' },
      { t: 'Khách tự chọn trả bằng tiền mặt, quét mã hoặc quẹt thẻ ngân hàng', why: 'Đó là Strategy: bên ngoài chọn một cách trả tiền, các cách không tự đổi sang nhau.' },
      { t: 'Người xem chọn sắp xếp danh sách theo tên, theo giá hoặc theo ngày', why: 'Đó là Strategy: một việc là sắp xếp, có nhiều cách làm để chọn.' },
      { t: 'Người lái xe chọn đi đường nhanh nhất, ngắn nhất hoặc ít trạm thu phí', why: 'Đó là Strategy: người lái chọn cách tìm đường, không có luật chuyển giữa các cách.' } ] },
    { id: 'sta-q12', stage: 2, level: 1, core: true, q: 'Vì sao chế độ điều khiển của người chơi hợp với ý tưởng State?', options: [
      { t: 'Vì mỗi minigame có một cách chấm điểm riêng', why: 'Nhiều cách làm cho một việc là bài toán của Strategy.' },
      { t: 'Vì cần lưu lại vị trí nhân vật để sau này quay về', why: 'Lưu để quay lại là việc của Memento.' },
      { t: 'Vì nhiều phần của game muốn được báo khi chế độ đổi', why: 'Báo tin là việc của Observer. Game có báo tin khi đổi chế độ, nhưng đó không phải lý do nghĩ tới State.' },
      { t: 'Vì cùng một phím mà phản ứng tùy game đang ở chế độ nào', ok: true, why: 'Đúng: đang đi dạo thì nhân vật đi, đang nói chuyện thì đứng yên.' } ] },
    { id: 'sta-q5', stage: 2, level: 1, core: true, q: 'So với State chuẩn, phần State trong game thiếu vai trò nào?', options: [
      { t: 'Context, vì không có nơi nào nhớ chế độ hiện tại', why: 'Context có thật, là `ModeController`.' },
      { t: 'Luật chuyển, vì màn hình nào cũng tự đổi được chế độ', why: 'Màn hình chỉ được xin. `ModeController` mới quyết định cho hay không.' },
      { t: 'ConcreteState, vì mỗi chế độ chỉ là một cái tên trong enum', ok: true, why: 'Đúng: không có class nào giữ hành vi của một chế độ. Vì vậy báo cáo xếp là biến thể.' },
      { t: 'Trạng thái ban đầu, vì vào game chưa có chế độ nào', why: 'Có trạng thái ban đầu: `ModeController` vừa tạo ra đã ở chế độ `EXPLORE`. Sau đó màn hình đăng nhập mới xin chế độ `MENU`.' } ] },
    { id: 'sta-q6', stage: 2, level: 2, s: 'request', q: 'Chế độ hiện tại là `MENU`, có nơi gọi `request(MENU)` lần nữa. Kết quả?', options: [
      { t: 'Trả về true và không phát `mode_changed`', ok: true, why: 'Đúng: dòng 26–27 thoát sớm. Chế độ không đổi nên không có gì để báo.' },
      { t: 'Trả về true và phát `mode_changed` thêm một lần', why: 'Lệnh `emit` nằm sau câu `return true` đầu tiên, không chạy tới.' },
      { t: 'Trả về false vì `_mode` khác `EXPLORE`', why: 'Điều kiện đó có, nhưng nằm ở câu `if` thứ hai, sau khi hàm đã trả về.' },
      { t: 'Báo lỗi vì một chế độ không được xin hai lần', why: 'Chú thích trong code ghi rõ: xin hai lần không sao.' } ] },
    { id: 'sta-q8', stage: 2, level: 3, s: 'overlay', q: 'Trong lúc hội thoại đang mở, có code gọi `show()` cho bản đồ. `bind_overlay()` xử lý thế nào?', options: [
      { t: 'Hội thoại bị đóng để nhường chỗ cho bản đồ', why: 'Không dòng nào đóng chế độ của người khác.' },
      { t: '`request(MAP)` trả false nên bản đồ bị ẩn lại', ok: true, why: 'Đúng: ẩn xong nó còn gọi `release(MAP)`, và lời gọi này bị bỏ qua.' },
      { t: 'Bản đồ vẫn hiện, nhưng không nhận phím bấm', why: '`view.hide()` ẩn hẳn bản đồ.' },
      { t: 'Yêu cầu được xếp hàng tới khi hội thoại kết thúc', why: '`ModeController` không có hàng đợi.' } ] },
    { id: 'sta-q9', stage: 2, level: 2, s: 'apply', q: 'Khi chế độ là `MAP`, phần nào vẫn nhận phím?', options: [
      { t: 'Bản đồ, để phím M hoặc Esc đóng được nó', ok: true, why: 'Đúng: `map_active` vẫn true ở chế độ `MAP`, còn `exploring` là false.' },
      { t: 'Bộ dò tương tác, để phím E mở được cửa', why: '`detector.enabled = exploring`, tức là false.' },
      { t: 'Người chơi, để di chuyển trong lúc xem bản đồ', why: '`set_controls_enabled(exploring)` nhận false.' },
      { t: 'Không phần nào, vì mọi đầu vào đều bị khóa', why: 'Nếu vậy thì không đóng được bản đồ bằng phím.' } ] },
    { id: 'sta-q10', stage: 2, level: 3, s: 'apply', q: 'Giả sử thêm chế độ câu cá và nhóm đặt luôn logic camera, đồng hồ, phím riêng của nó vào `_on_mode_changed()`. Điều gì đáng lo nhất?', options: [
      { t: '`ModeController` không thể có quá sáu giá trị enum', why: 'Thêm giá trị enum không có giới hạn như vậy.' },
      { t: 'Mọi minigame phải đổi cách gọi `request()`', why: 'Các nơi gọi cũ không bị ảnh hưởng.' },
      { t: 'Logic riêng dồn thành thêm nhiều nhánh `if` ở đây', ok: true, why: 'Đúng: đó là dấu hiệu nên cân nhắc class cho từng trạng thái.' },
      { t: 'Signal `mode_changed` không truyền được chế độ mới', why: 'Signal truyền giá trị enum, thêm giá trị vẫn chạy.' } ] },
  ],

  cards: [
    { id: 'sta-c1', stage: 1, f: 'State giải quyết bài toán gì?', b: 'Cùng một thao tác nhưng phản ứng khác nhau theo trạng thái. Viết bằng `if` thì hàm nào cũng phải hỏi lại. State gom phản ứng của mỗi trạng thái vào một class.' },
    { id: 'sta-c2', stage: 1, f: 'State có ba vai trò nào?', b: '**Context**: giữ trạng thái hiện tại và nhờ nó trả lời. **State**: quy định chung (interface). **ConcreteState**: class ghi phản ứng của một trạng thái.' },
    { id: 'sta-c9', stage: 1, f: 'State hay Strategy: câu hỏi phân biệt nhanh?', b: 'Có luật “đang ở A thì được sang B” không? Có → State. Không, bên ngoài tự chọn một cách làm → Strategy.' },
    { id: 'sta-c3', stage: 1, f: 'Ai quyết định chuyển sang trạng thái nào?', b: 'Luật chuyển đơn giản, cố định: để Context. Luật phụ thuộc điều kiện lúc chạy: để chính các trạng thái, nhưng khi đó chúng phải biết nhau.' },
    { id: 'sta-c4', stage: 1, f: 'Enum với `if` khác State chuẩn ở đâu?', b: 'Enum chỉ là danh sách tên, phản ứng nằm trong các câu `if` ở nơi khác. State chuẩn: mỗi trạng thái là một class tự biết phải làm gì.' },
    { id: 'sta-c5', stage: 2, f: 'State nằm ở đâu trong game?', b: 'Ở chế độ điều khiển. `ModeController` là Context. Enum `Mode` thay cho các class trạng thái. `GameplayRoot` khóa hoặc mở nhân vật.' },
    { id: 'sta-c10', stage: 2, f: 'Vì sao không để mỗi màn hình tự khóa nhân vật?', b: 'Hai màn hình chồng nhau thì cái đóng trước mở khóa, nhân vật đi được khi cái kia còn mở. `ModeController` chỉ giữ một chế độ, nên hai màn hình khác chế độ không cùng mở được.' },
    { id: 'sta-c8', stage: 2, f: 'Khi nào nhóm nên đổi enum thành State chuẩn?', b: 'Khi nhiều chế độ có việc riêng lúc vào, lúc ra, lúc đang chạy. Hiện các chế độ gần như chỉ khác ở khóa hay mở nhân vật, nên enum là đủ.' },
  ],

  viva: [
    { id: 'sta-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của State pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'prob', label: 'Vấn đề: hành vi phụ thuộc trạng thái, if/switch lặp khắp nơi', w: 3, any: ['cùng một nút', 'cùng nút', 'cùng một hành động', 'cùng một thao tác', 'lúc này + lúc khác', 'đang nghỉ + đang giặt', 'lúc nghỉ + lúc giặt', 'đang ở trạng thái nào', 'cũng phải hỏi', 'đổi cách cư xử', 'đổi cách phản ứng', 'theo tình huống', 'tùy tình huống', 'tùy lúc', 'tự if', 'if else', 'if/else', 'switch', 'câu if', 'chuỗi if', 'câu điều kiện', 'khối điều kiện', 'rẽ nhánh', 'phụ thuộc vào trạng thái', 'phụ thuộc trạng thái', 'hành vi + theo trạng thái', 'hành vi + trạng thái + thay đổi', 'phản ứng khác', 'đầy if', 'đống if', 'nhiều if', 'if lặp', 'if + lặp lại', 'ứng xử khác', 'cư xử khác', 'hành xử khác', 'tùy trạng thái', 'tùy vào trạng thái', 'tùy + trạng thái', 'phải kiểm tra đang ở', 'if khắp nơi', 'hàm nào cũng', 'hành vi biến đổi', 'làm việc khác', 'hành vi + tình trạng', 'nhiều nhánh', 'mấy nhánh', 'ba nhánh'], hint: 'Trước khi có State, các hàm của đối tượng trông như thế nào?' },
        { id: 'enc', label: 'Mỗi trạng thái là một class giữ hành vi của mình, sau interface chung', w: 4, any: ['mỗi trạng thái + class', 'mỗi trạng thái + lớp', 'từng trạng thái + class', 'từng trạng thái + lớp', 'trạng thái thành class', 'trạng thái thành lớp', 'interface state', 'concretestate', 'concrete state', 'lớp trạng thái', 'class trạng thái', 'mỗi state + class', 'mỗi state + lớp', 'mỗi lúc + class', 'mỗi lúc + lớp', 'mỗi thẻ + class', 'mỗi chế độ + class', 'mỗi tình trạng + class', 'các trạng thái + class riêng', 'các trạng thái + lớp riêng', 'một trạng thái + class', 'một trạng thái + lớp'], hint: 'Hành vi của từng trạng thái được đặt ở đâu?' },
        { id: 'del', label: 'Context ủy quyền cho trạng thái hiện tại; chuyển là đổi đối tượng', w: 3, any: ['nhờ nó', 'hỏi nó', 'hỏi thẻ', 'theo thẻ', 'đổi thẻ', 'đổi sang thẻ', 'giữ một thẻ', 'cài một thẻ', 'thẻ đang cài', 'đang gắn', 'giữ một cái', 'trạng thái đang giữ', 'ủy quyền', 'ủy thác', 'delegate', 'giao việc', 'giao cho', 'trỏ sang', 'đổi đối tượng', 'thay đối tượng', 'context giữ', 'context + tham chiếu', 'setstate', 'gọi qua trạng thái', 'chuyển lời', 'trạng thái hiện tại + gọi', 'giữ cái hiện tại', 'gọi hàm trên', 'gán state', 'gán trạng thái', 'đổi state', 'giữ một biến state', 'giữ một state', 'giữ trạng thái hiện tại', 'chuyển việc', 'nhờ đối tượng', 'nhờ object', 'nhờ trạng thái', 'thay object', 'đối tượng khác', 'object khác', 'đẩy việc'], hint: 'Context làm gì khi nhận một lời gọi?' },
      ],
      wrong: [
        { any: ['state dùng để lưu', 'state pattern dùng để lưu', 'state là để lưu', 'state giúp lưu', 'state để lưu', 'state lưu lại', 'state pattern lưu lại', 'state dùng để undo', 'state pattern dùng để undo', 'state để undo', 'state dùng để hoàn tác', 'state chụp lại', 'state là chụp lại', 'state là lưu lại'], fix: 'Đó là Memento. State quyết định **hành vi** theo trạng thái hiện tại, không cất bản chụp để khôi phục.' },
        { any: ['nhiều cách làm cho một việc', 'nhiều cách làm một việc', 'mỗi cách một class', 'mỗi cách làm một class', 'mỗi thuật toán', 'client chọn cái nào', 'muốn dùng cái nào'], fix: 'Đó là Strategy: một việc có nhiều cách làm, bên ngoài chọn. State là phản ứng tùy **trạng thái**, và có luật chuyển.' },
        { any: ['context kế thừa state', 'context kế thừa từ state', 'context kế thừa trạng thái'], fix: 'Context không kế thừa State. Nó **giữ** một State (HAS-A) và ủy quyền.' },
      ],
      model: 'State dùng khi một object phản ứng khác nhau tùy trạng thái. Nếu viết bằng if thì hàm nào cũng phải hỏi đang ở trạng thái nào. State đưa mỗi trạng thái vào một class riêng, tất cả theo chung một interface. Context giữ trạng thái hiện tại và nhờ nó xử lý. Chuyển trạng thái là Context đổi sang giữ object khác. Ví dụ máy giặt: cùng nút Start, đang nghỉ thì chạy, đang giặt thì tạm dừng.',
      memo: 'Mỗi trạng thái một class, Context chỉ chuyển lời.',
      follow: [
        { miss: 'del', q: 'Vậy khi có lời gọi tới, Context xử lý thế nào nếu không còn câu if nào?', points: [
          { id: 'call', label: 'Gọi cùng phương thức trên đối tượng trạng thái hiện tại', w: 5, any: ['ủy quyền', 'chuyển lời', 'chuyển cho', 'giao cho', 'delegate', 'giao việc', 'gọi thẳng', 'gọi hàm', 'gọi cùng', 'gọi phương thức', 'gọi state', 'gọi trên', 'context gọi', 'nó gọi', 'chỉ gọi', 'viết state', 'chuyển việc', 'chuyển tiếp', 'đẩy việc', 'nhờ object', 'nhờ đối tượng', 'nhờ trạng thái', 'nhờ state'], hint: 'Context đang giữ thứ gì có thể trả lời thay nó?' },
          { id: 'poly', label: 'Đa hình chọn đúng class đang giữ', w: 5, any: ['đa hình', 'polymorphism', 'trạng thái hiện tại', 'đối tượng hiện tại', 'đang giữ', 'class cụ thể', 'lớp cụ thể', 'đang cầm', 'trỏ tới', 'code của class đó', 'hàm của class đó', 'hàm tương ứng của class', 'object thật', 'tùy trạng thái', 'tùy state', 'class nào', 'lớp nào', 'object nào', 'đối tượng nào'], hint: 'Vì sao cùng một dòng gọi lại chạy code khác nhau?' } ],
          wrong: [{ any: ['context tự kiểm tra', 'context kiểm tra', 'context dùng if', 'context dùng switch', 'context tự xử lý', 'máy tự kiểm tra'], fix: 'Context không tự kiểm tra trạng thái. Nó gọi thẳng object trạng thái đang giữ.' }],
          model: 'Context gọi cùng phương thức đó trên trạng thái hiện tại mà nó đang giữ. Nhờ đa hình, class trạng thái nào đang được giữ thì code của class đó chạy.' },
        { q: 'Cái giá phải trả khi dùng State là gì?', points: [
          { id: 'cls', label: 'Nhiều class hơn', w: 6, any: ['nhiều class', 'nhiều lớp', 'thêm class', 'thêm lớp', 'số lớp', 'số class', 'phức tạp', 'số lượng class', 'số lượng lớp', 'mười class', 'tăng class', 'mỗi trạng thái một class', 'mỗi trạng thái một file', 'quá tay', 'class tăng', 'nhiều file', 'thêm file', 'nhiều code', 'cồng kềnh', 'rườm rà', 'số file', 'thêm nhiều class'], hint: 'Đếm số class trước và sau.' },
          { id: 'dep', label: 'Phép chuyển rải ra, các trạng thái biết nhau; hoặc thêm hành động phải sửa mọi trạng thái', w: 4, any: ['phụ thuộc nhau', 'phụ thuộc vào nhau', 'biết nhau', 'phân tán', 'rải rác', 'khó thấy', 'khó theo dõi', 'sửa interface', 'thêm hành động', 'thêm phương thức', 'nằm rải', 'rải trong', 'rải ra', 'phải biết', 'phải bổ sung', 'thêm một hàm', 'mở hết', 'khó hình dung', 'ràng buộc', 'dính nhau', 'sửa hết', 'sửa tất cả', 'sửa mọi', 'khó hình dung toàn bộ', 'khó nhìn', 'phụ thuộc lẫn nhau', 'toàn cục', 'nhiều chỗ'], hint: 'Ai giữ sơ đồ chuyển trạng thái?' } ],
          model: 'Số class tăng theo số trạng thái. Nếu các trạng thái tự chuyển thì chúng phụ thuộc vào nhau và khó thấy toàn bộ sơ đồ. Thêm một hành động mới cũng phải sửa interface và các trạng thái.' },
      ] },

    { id: 'sta-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng State cho chế độ điều khiển của người chơi? Nếu không dùng thì sao?',
      points: [
        { id: 'why', label: 'Cùng một phím nhưng phản ứng tùy chế độ: lúc được đi, lúc phải đứng yên', w: 3, any: ['tùy chế độ', 'tùy vào chế độ', 'tùy theo chế độ', 'theo chế độ', 'theo từng chế độ', 'phụ thuộc chế độ', 'phụ thuộc vào chế độ', 'đang ở chế độ nào', 'mỗi chế độ', 'tùy trạng thái', 'theo trạng thái', 'cùng một phím', 'cùng phím', 'cùng một nút', 'phản ứng khác', 'đứng yên', 'không được đi', 'không cho đi', 'không được di chuyển', 'không di chuyển', 'chỉ được đi', 'lúc được đi', 'lúc thì'], hint: 'Bấm phím di chuyển lúc đi dạo và lúc đang nói chuyện thì khác nhau ra sao?' },
        { id: 'bad', label: 'Không dùng: mỗi màn hình tự khóa, cái đóng trước mở khóa khi cái kia còn mở', w: 4, any: ['tự khóa', 'tự mở khóa', 'đóng trước', 'tắt trước', 'chồng nhau', 'chồng lên', 'đè nhau', 'đè lên', 'còn mở', 'còn đang mở', 'vẫn mở', 'vẫn đang mở', 'chưa đóng', 'cái kia', 'màn hình kia', 'đi được trong khi', 'mở khóa nhầm', 'mở khóa sớm', 'hai màn hình', 'biến cờ', 'nhiều cờ', 'cờ riêng', 'nhiều biến', 'mỗi nơi một kiểu', 'cùng mở', 'sẽ giành', 'giành nhau khóa', 'đi mất', 'bỏ đi giữa', 'dù đang nói chuyện', 'dù hội thoại', 'quên một cái'], hint: 'Hai màn hình cùng mở, mỗi cái tự khóa nhân vật. Đóng một cái thì sao?' },
        { id: 'good', label: 'Dùng rồi: một nơi giữ một chế độ, màn hình nào mở cũng phải xin', w: 3, any: ['một nơi', 'một chỗ', 'duy nhất', 'đúng một chế độ', 'chỉ một chế độ', 'chỉ có một chế độ', 'một chế độ tại', 'phải xin', 'chỉ cần xin', 'xin lúc mở', 'xin khi mở', 'xin chế độ', 'xin trước', 'xin phép', 'trả lúc đóng', 'trả khi đóng', 'bị từ chối', 'tập trung', 'gom lại', 'gom về', 'quản lý chung', 'không giành', 'modecontroller giữ', 'modecontroller quản'], hint: 'Ai nhớ game đang ở chế độ nào, và màn hình muốn mở thì phải làm gì?' },
      ],
      wrong: [{ any: ['state để lưu', 'state dùng để lưu', 'state giúp lưu', 'để lưu lại trạng thái', 'để khôi phục trạng thái'], fix: 'Lưu để quay lại là việc của Memento. State quyết định **phản ứng** ngay lúc này.' }],
      model: 'Cùng một phím di chuyển, lúc đi dạo thì nhân vật đi, lúc nói chuyện hay mở menu thì phải đứng yên. Phản ứng tùy chế độ nên em dùng ý tưởng của State, ở dạng biến thể bằng enum. Nếu không dùng, mỗi màn hình tự khóa và tự mở khóa nhân vật. Hai màn hình chồng lên nhau, cái đóng trước mở khóa, nhân vật đi được trong khi cái kia vẫn mở. Vì vậy em để một nơi duy nhất là ModeController giữ chế độ. Màn hình nào cũng phải xin lúc mở và trả lúc đóng.',
      memo: 'Một nơi giữ chế độ, ai muốn mở thì xin.',
      follow: [
        { miss: 'bad', q: 'Bản đồ và menu cùng mở, mỗi cái tự khóa nhân vật. Đóng bản đồ thì chuyện gì xảy ra?', points: [
          { id: 'free', label: 'Nhân vật được mở khóa', w: 6, any: ['mở khóa', 'là đi được', 'thì đi được', 'vẫn đi được', 'lại đi được', 'sẽ đi được', 'nhân vật đi được', 'đi được luôn', 'đi được dù', 'đi được trong', 'đi được phía', 'đi được sau', 'đi được dưới', 'nhân vật đi lại được', 'thì đi lại được', 'là đi lại được', 'sẽ đi lại được', 'đi lại được luôn', 'đi lại được dù', 'đi lại được trong', 'đi lại được phía', 'nhân vật di chuyển được', 'thì di chuyển được', 'di chuyển được luôn', 'chạy được', 'hết khóa', 'bật lại', 'được thả', 'được đi', 'đi mất', 'chạy đi', 'đi lung tung'], hint: 'Bản đồ đóng thì nó làm gì với nhân vật?' },
          { id: 'while', label: 'Trong khi menu vẫn còn mở', w: 4, any: ['còn mở', 'vẫn mở', 'vẫn đang mở', 'menu đang', 'chưa đóng', 'dù menu', 'trong khi menu', 'không biết menu', 'sau menu', 'dưới menu', 'menu vẫn', 'menu còn'], hint: 'Bản đồ có biết menu còn mở không?' } ],
          wrong: [{ any: ['vẫn đứng yên', 'vẫn bị khóa', 'vẫn khóa', 'không đi được', 'chưa đi được', 'không di chuyển được', 'không đi lại được'], fix: 'Ngược lại: bản đồ đóng là tự mở khóa, nên nhân vật đi được dù menu còn mở.' }],
          model: 'Bản đồ đóng thì tự mở khóa nhân vật, vì nó không biết menu còn mở. Thế là nhân vật đi lại được phía sau menu.' },
        { q: 'Giờ nhóm thêm một minigame mới. Phần khóa nhân vật em phải làm gì?', points: [
          { id: 'ask', label: 'Xin chế độ lúc mở, trả lại lúc đóng', w: 6, any: ['xin', 'request', 'trả lại', 'trả lúc', 'trả khi', 'release'], hint: 'Màn hình nào muốn mở cũng phải làm một việc trước.' },
          { id: 'reuse', label: 'Không tự khóa nhân vật, phần đó dùng lại', w: 4, any: ['không tự khóa', 'không cần khóa', 'không phải khóa', 'không cần tự', 'không phải tự', 'dùng lại', 'có sẵn', 'giữ nguyên', 'không phải sửa', 'không cần sửa', 'gameplayroot', 'tự động', 'đã lo'], hint: 'Việc khóa nhân vật đã có nơi nào lo?' } ],
          wrong: [{ any: ['minigame tự khóa', 'minigame phải tự khóa', 'em tự khóa', 'phải tự khóa', 'thì tự khóa'], fix: 'Minigame không tự khóa nhân vật. Nó xin chế độ, còn `GameplayRoot` khóa.' }],
          model: 'Minigame chỉ cần xin chế độ lúc mở và trả lại lúc đóng. Nó không tự khóa nhân vật, vì GameplayRoot đã lo việc đó mỗi khi chế độ đổi.' },
      ] },

    { id: 'sta-v2', level: 'co-ban', kind: 'khac', q: 'State khác Strategy ở chỗ nào? Hai pattern này nhìn rất giống nhau.',
      points: [
        { id: 'intent', label: 'Khác ý định', w: 3, any: ['ý định', 'mục đích', 'intent', 'mục tiêu', 'ý đồ', 'dùng để làm gì', 'bài toán khác', 'vấn đề khác', 'bài toán + khác', 'vấn đề + khác', 'nhu cầu'], hint: 'Hai pattern khác nhau ở hình vẽ hay ở điều gì?' },
        { id: 'state', label: 'State: hành vi đổi theo trạng thái, có luật chuyển sang trạng thái kế', w: 4, any: ['mỗi lúc phản ứng', 'có luật', 'theo luật', 'được sang', 'sang được', 'sang đang giặt', 'thì sang', 'sang thẻ', 'tự đổi thẻ', 'thẻ này sang thẻ kia', 'chuyển trạng thái', 'tự chuyển', 'trạng thái kế', 'trạng thái tiếp', 'trạng thái bên trong', 'trạng thái nội bộ', 'luật chuyển', 'phép chuyển', 'transition', 'tự đổi', 'chuyển sang trạng thái', 'sang trạng thái khác', 'sang trạng thái', 'qua trạng thái', 'từ trạng thái này', 'dẫn sang', 'tự nhảy', 'tự động chuyển', 'chuyển sang', 'chuyển qua', 'tự động đổi', 'tự nó đổi', 'theo sự kiện', 'đèn giao thông', 'tự biến'], hint: 'Trong State, từ đối tượng này có đường sang đối tượng khác không?' },
        { id: 'st', label: 'Strategy: bên ngoài chọn thuật toán, các strategy độc lập', w: 3, any: ['bên ngoài tự chọn', 'mình tự chọn', 'người dùng tự chọn', 'người ta chọn', 'thu ngân', 'chọn một cách', 'chọn kiểu giá', 'không liên quan', 'client chọn', 'bên ngoài chọn', 'người dùng chọn', 'người gọi chọn', 'chọn thuật toán', 'chọn cách', 'chọn từ bên ngoài', 'không biết nhau', 'độc lập', 'được chọn', 'client tự', 'client quyết định', 'client là người', 'client đưa', 'client truyền', 'người dùng + quyết định', 'bên ngoài quyết định', 'không liên quan nhau', 'không dẫn tới', 'không dẫn sang', 'người gọi quyết định', 'mình chọn', 'ngang hàng', 'từ bên ngoài', 'truyền vào', 'bên ngoài đưa', 'tự lấy', 'mình quyết định', 'client + chọn', 'bên ngoài + chọn', 'người dùng + chọn', 'người ngoài chọn', 'người ngoài tự chọn'], hint: 'Với Strategy, ai chọn và các strategy có liên quan nhau không?' },
      ],
      wrong: [{ any: ['strategy không đổi được', 'strategy không thay đổi được', 'strategy cố định lúc biên dịch'], fix: 'Strategy cũng đổi được lúc chạy. Khác biệt là mục đích và ai quyết định việc đổi.' }],
      swap: 'Bạn đang nói ngược. State mới có luật chuyển từ trạng thái này sang trạng thái kia, còn Strategy là bên ngoài chọn một cách làm.',
      sides: [
        { name: ['state'], says: ['mỗi lúc phản ứng', 'có luật', 'luật chuyển', 'luật từ', 'luật đi từ', 'tự chuyển', 'tự động chuyển', 'tự đổi', 'tự động đổi', 'tự nhảy', 'chuyển trạng thái', 'sang trạng thái', 'trạng thái này sang', 'trạng thái kế', 'trạng thái tiếp', 'tùy trạng thái', 'theo trạng thái', 'trạng thái bên trong', 'thẻ này sang thẻ kia', 'máy giặt', 'đang nghỉ', 'đang giặt', 'bấm start', 'đèn giao thông', 'đang ở a', 'người dùng không chọn', 'không do', 'không phải do', 'tự đổi thẻ', 'sang thẻ kia', 'thì sang', 'người dùng chỉ bấm', 'không ai chọn', 'phải biết nhau', 'rồi chuyển sang'] },
        { name: ['strategy', 'stratergy', 'chiến lược'], says: ['bên ngoài chọn', 'bên ngoài quyết định', 'chọn từ bên ngoài', 'chọn từ ngoài', 'người dùng chọn', 'người gọi chọn', 'client chọn', 'client quyết định', 'mình chọn', 'chọn một cách', 'chọn cách', 'chọn thuật toán', 'chọn một thuật toán', 'nhiều thuật toán', 'các thuật toán', 'nhiều cách làm', 'các cách làm', 'mấy cách làm', 'không biết nhau', 'độc lập với nhau', 'không liên quan', 'thu ngân', 'kiểu giá', 'giá thành viên', 'giờ vàng', 'quán nước', 'cách tính', 'không có luật', 'không tự chuyển', 'không tự đổi', 'không có chuyện tự', 'không có chuyện chuyển', 'không có chuyện thẻ', 'không có chuyện cái', 'người dùng tự chọn', 'client tự chọn', 'người ta chọn', 'cắm thẻ', 'nhiều cách làm một việc', 'nhiều cách làm cho một việc'] },
      ],
      model: 'Code nhìn giống nhau nhưng khác mục đích. Với State, phản ứng đổi theo trạng thái, và có luật chuyển từ trạng thái này sang trạng thái kia. Ví dụ máy giặt đang nghỉ, bấm Start thì sang đang giặt. Với Strategy, bên ngoài chọn một cách làm cho công việc, các cách làm không biết nhau. Ví dụ thu ngân chọn giá thành viên hay giá giờ vàng. Mẹo của em là thử vẽ mũi tên “rồi chuyển sang”: vẽ được thì là State.',
      memo: 'Có mũi tên “rồi chuyển sang” thì là State.',
      follow: [
        { q: 'Trong game, màn hình nào muốn mở thì tự xin đổi chế độ. Vậy là bên ngoài chọn, sao không gọi là Strategy?', points: [
          { id: 'rule', label: 'Bên ngoài chỉ xin; ModeController quyết định theo chế độ hiện tại', w: 6, any: ['chỉ xin', 'chỉ yêu cầu', 'chỉ đề nghị', 'từ chối', 'trả false', 'trả về false', 'modecontroller quyết định', 'context quyết định', 'quyền quyết định', 'tùy chế độ hiện tại', 'luật chuyển', 'gửi yêu cầu', 'bên quyết', 'mới quyết', 'không cho', 'chưa chắc', 'đồng ý hay', 'modecontroller xem', 'xin phép', 'được hay không', 'mới cho', 'cho phép', 'không có quyền'], hint: 'Lời gọi đó có luôn được chấp nhận không?' },
          { id: 'noalg', label: 'Chế độ không phải các thuật toán cho cùng một việc', w: 4, any: ['không phải thuật toán', 'không phải cách làm', 'không thay thế', 'không cùng một việc', 'tình huống', 'trạng thái của game', 'là trạng thái', 'tình trạng', 'cách làm một việc', 'không phải nhiều cách', 'không phải các cách', 'đâu phải là các cách', 'đâu phải các cách', 'đâu phải thuật toán', 'đâu phải là thuật toán', 'không phải hai cách', 'không phải là hai cách', 'hoàn cảnh', 'ngữ cảnh'], hint: 'MENU và MINIGAME có phải hai cách làm cùng một việc?' } ],
          model: 'Bên ngoài chỉ xin. ModeController quyết định dựa trên chế độ hiện tại và có thể từ chối. Hơn nữa MENU hay MINIGAME không phải các thuật toán cho cùng một việc mà là trạng thái của game, có luật chuyển rõ ràng.' },
      ] },

    { id: 'sta-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án áp dụng State ở đâu? Chỉ rõ từng vai trò và phần nào khác với State chuẩn.',
      points: [
        { id: 'feat', label: 'Tính năng: chế độ điều khiển, chỉ EXPLORE được di chuyển', w: 2, any: ['chế độ điều khiển', 'khóa di chuyển', 'khóa nhân vật', 'khóa điều khiển', 'đứng yên', 'không được di chuyển', 'không di chuyển', 'không đi lại', 'explore', 'quyền điều khiển', 'khóa + nhân vật', 'khóa + di chuyển', 'không được đi', 'không đi được', 'được đi lại', 'mới được đi', 'chế độ chơi', 'chế độ game', 'không cho đi'], hint: 'Người chơi thấy điều gì khi mở menu?' },
        { id: 'ctx', label: 'Context là ModeController', w: 3, any: ['modecontroller', 'mode controller', 'mode_controller'], hint: 'Class nào giữ chế độ hiện tại?' },
        { id: 'enum', label: 'Trạng thái là enum Mode, không phải các class', w: 3, any: ['enum', 'không có class state', 'không có lớp state', 'không có class cho', 'không có lớp cho', 'hằng số', 'không có class', 'không có lớp'], hint: 'Các trạng thái được biểu diễn bằng gì?' },
        { id: 'app', label: 'GameplayRoot áp dụng hành vi', w: 2, any: ['_on_mode_changed', 'gameplayroot + khóa', 'gameplayroot + áp dụng', 'gameplayroot + nghe', 'gameplayroot + nhận', 'gameplayroot + thi hành', 'gameplayroot + xử lý', 'gameplayroot + mode_changed', 'gameplayroot + di chuyển', 'gameplayroot + hành vi', 'gameplayroot + thực hiện', 'gameplayroot + nhân vật', 'gameplayroot + signal', 'gameplayroot + tắt', 'gameplayroot + đứng yên', 'gameplayroot + cho đi'], hint: 'Ai thực sự khóa nhân vật?' },
      ],
      wrong: [{ any: ['gameplayroot là context', 'context là gameplayroot', 'npc là context'], fix: 'Context của ví dụ này là `ModeController`. `GameplayRoot` tạo nó và áp dụng hành vi.' }],
      model: 'State nằm ở chế độ điều khiển của người chơi: chỉ khi EXPLORE nhân vật mới được đi lại. Context là ModeController, giữ chế độ hiện tại và luật chuyển. Trạng thái là enum Mode với các giá trị như DIALOGUE, MENU, MINIGAME. Khi chế độ đổi, GameplayRoot khóa hoặc mở nhân vật. Khác với State chuẩn, không có class cho từng trạng thái; phản ứng chủ yếu nằm trong các câu điều kiện ở GameplayRoot. Vì vậy báo cáo chỉ xếp là biến thể.',
      memo: 'ModeController giữ, enum gọi tên, GameplayRoot thi hành.',
      follow: [
        { miss: 'enum', q: 'Vậy các ConcreteState trong game là những class nào?', points: [
          { id: 'none', label: 'Không có class nào, chỉ là giá trị enum', w: 10, any: ['không có class', 'không có lớp', 'không có cái nào', 'không có ạ', 'không có concretestate', 'dạ không có', 'chỉ là enum', 'dùng enum', 'bằng enum', 'giá trị enum', 'giá trị của enum', 'giá trị trong enum', 'tên trong enum', 'không phải class', 'không phải lớp', 'con số', 'chỉ là tên', 'chỉ là cái tên', 'chỉ là một cái tên', 'chỉ là giá trị', 'chỉ là một giá trị'], hint: 'Mỗi chế độ trong game có class riêng không?' } ],
          model: 'Không có class ConcreteState nào. Mỗi trạng thái chỉ là một giá trị của enum Mode, nên nhóm ghi là biến thể.' },
        { q: 'Trong game này, ai quyết định việc chuyển trạng thái: Context hay các trạng thái?', points: [
          { id: 'ctx', label: 'Context, tức ModeController', w: 5, any: ['context quyết', 'là context', 'do context', 'context giữ', 'context ạ', 'dạ context', 'ở context', 'trong context', 'bên context', 'modecontroller', 'mode controller', 'request'], hint: 'Class nào giữ luật chuyển?' },
          { id: 'why', label: 'Vì luật cố định, enum không có hành vi nên không tự chuyển được', w: 5, any: ['cố định', 'enum không', 'qua explore', 'về explore', 'từ explore', 'không có hành vi', 'không có phương thức', 'đơn giản', 'một chỗ', 'tập trung', 'chỉ là con số', 'là con số', 'enum chỉ', 'đâu có code', 'không có code', 'ít thay đổi', 'không thay đổi', 'để ở một chỗ', 'không có hàm', 'dễ kiểm soát', 'dễ nhìn', 'gom', 'không tự'], hint: 'Luật chuyển có hay thay đổi không?' } ],
          wrong: [{ any: ['trạng thái tự quyết', 'các trạng thái quyết định', 'trạng thái tự chuyển', 'chế độ tự chuyển', 'enum tự chuyển', 'enum quyết định', 'màn hình tự quyết', 'không phải context'], fix: 'Trong game này Context quyết định: luật nằm trong `ModeController`, các chế độ chỉ là cái tên.' }],
          model: 'Context quyết định: luật nằm trong request và release của ModeController. Hợp lý vì luật cố định, mọi phép chuyển đều qua EXPLORE; còn enum không có hành vi nên không tự chuyển được.' },
      ] },

    { id: 'sta-v4', level: 'ung-dung', s: 'request', q: 'Đọc `request()`: có những kết quả nào, và vì sao hàm trả về bool?',
      points: [
        { id: 'same', label: 'Trùng chế độ hiện tại: true, không phát signal', w: 3, any: ['trùng', 'xin lại', 'gọi lại', 'hai lần', 'lần nữa', 'đang là chế độ đó', 'bằng chế độ hiện tại', 'cùng chế độ', 'giống chế độ hiện tại', 'đúng chế độ đang', 'mode == _mode', 'không phát', 'xin đúng', 'cái đang có', 'đang giữ rồi', 'giống chế độ', 'giống y', 'chế độ đang có', 'không thông báo', 'không có gì thay đổi', 'không đổi gì', 'đã ở chế độ', 'bằng với', 'đã có rồi', 'không emit', 'coi như'], hint: 'Câu `if` đầu tiên xử lý trường hợp nào?' },
        { id: 'ok', label: 'Đang EXPLORE: đổi chế độ, phát mode_changed, trả true', w: 3, any: ['mode_changed', 'phát signal', 'phát tín hiệu', 'đang explore', 'đang ở explore', 'từ explore', 'nếu là explore', 'đổi chế độ', 'được chấp nhận', 'gán chế độ', 'cho đổi', 'đang rảnh', 'thông báo ra', 'emit', 'ở explore', 'đổi sang', 'chuyển sang chế độ'], hint: 'Khi nào yêu cầu được chấp nhận?' },
        { id: 'no', label: 'Chế độ khác đang giữ: false, nơi gọi biết để không mở màn hình', w: 4, any: ['trả false', 'trả về false', 'là false', 'false', 'từ chối', 'không mở', 'không được mở', 'bị chặn', 'nói không', 'không xin được', 'không cho', 'đang bận', 'giữ quyền', 'chế độ khác + không'], hint: 'Đang hội thoại mà xin mở menu thì sao? Nơi gọi dùng kết quả đó để làm gì?' },
      ],
      wrong: [{ any: ['xếp hàng đợi', 'đưa vào hàng đợi', 'đóng màn hình cũ', 'đưa + vào hàng đợi', 'vẫn chuyển thẳng sang', 'luôn chuyển thẳng sang', 'tự đóng màn hình'], fix: '`request()` không xếp hàng và không đóng màn hình của ai. Không được thì trả false ngay.' }],
      model: 'Có ba kết quả. Nếu xin đúng chế độ đang giữ, hàm trả về true và không phát signal, nên gọi hai lần không sao. Nếu đang ở EXPLORE, nó đổi chế độ, phát mode_changed rồi trả true. Nếu chế độ khác đang giữ quyền, nó trả về false và không đổi gì. Trả bool để nơi gọi biết mình có được quyền hay không: PianoWiring nhận false thì không mở màn hình, còn bản đồ thì tự ẩn đi.',
      memo: 'Trùng thì gật, rảnh thì đổi, bận thì từ chối.',
      follow: [
        { q: '`PianoWiring.open()` đã gọi `request(MINIGAME)` rồi, sao còn kiểm tra `is_exploring()` trước đó?', points: [
          { id: 'dup', label: 'Vì request trả true khi MINIGAME đang được trò khác giữ', w: 7, any: ['trả true', 'trả về true', 'vẫn true', 'vẫn được true', 'trò khác', 'minigame khác', 'đang là minigame', 'đã là minigame', 'trùng chế độ', 'cùng chế độ', 'xin đúng chế độ', 'ra true', 'được chấp nhận', 'gật', 'chấp nhận luôn', 'cũng true', 'nhận true', 'vẫn cho', 'vẫn đồng ý'], hint: 'Nếu một minigame khác đang mở thì `request(MINIGAME)` trả gì?' },
          { id: 'two', label: 'Nếu không kiểm tra, hai màn hình có thể cùng mở', w: 3, any: ['cùng mở', 'hai màn hình', 'mở đè', 'hai trò', 'cùng giữ', 'cùng lúc', 'chồng nhau', 'chồng lên', 'mở chồng', 'đè nhau', 'hai cái', 'cả hai', 'đè lên'], hint: 'Hậu quả là gì?' } ],
          model: 'Vì nếu một minigame khác đang giữ MINIGAME thì request vẫn trả true do trùng chế độ. Kiểm tra is_exploring trước để hai màn hình không cùng mở.' },
        { q: 'Vì sao `release()` phải nhận tham số `mode`, mà không chỉ viết `release()` là về EXPLORE?', points: [
          { id: 'stale', label: 'Để bỏ qua lời trả của màn hình không giữ quyền', w: 6, any: ['bỏ qua', 'không giữ quyền', 'không phải chế độ hiện tại', 'lời trả lạc', 'trả nhầm', 'stale', 'kiểm tra đúng', 'so với chế độ hiện tại', 'không còn hiệu lực', 'không nắm quyền', 'không có quyền', 'không khớp', 'không có tác dụng', 'không làm gì', 'xin không được', 'bị từ chối', 'chưa được cấp', 'so sánh', 'đúng người', 'không phải của mình', 'khác chế độ', 'trùng với chế độ', 'đúng cái', 'lơ đi', 'không đúng thì', 'khác nhau nên', 'không đúng chế độ'], hint: 'Bản đồ gọi `release()` lúc đang hội thoại thì sao?' },
          { id: 'eff', label: 'Nếu không, nhân vật được mở khóa khi màn hình khác còn mở', w: 4, any: ['mở khóa', 'mất quyền', 'về explore', 'đi được', 'di chuyển', 'đi lại', 'còn mở', 'đang mở', 'chạy đi', 'được thả', 'thả nhân vật'], hint: 'Người chơi sẽ thấy lỗi gì?' } ],
          model: 'Để ModeController bỏ qua lời trả từ màn hình không giữ quyền. Nếu không, bản đồ bị từ chối rồi gọi release sẽ đưa game về EXPLORE, và nhân vật đi được khi hội thoại còn mở.' },
      ] },

    { id: 'sta-v5', level: 'tinh-huong', q: 'Nhóm muốn thêm chế độ câu cá, có camera, đồng hồ đếm và phím riêng. Em sửa những gì, và có giữ enum không?',
      points: [
        { id: 'add', label: 'Thêm một giá trị vào enum; nơi mở gọi request/release', w: 3, any: ['thêm giá trị', 'thêm một giá trị', 'thêm vào enum', 'giá trị enum', 'giá trị mới', 'thêm enum', 'request', 'thêm mode', 'vào enum', 'cho enum', 'trong enum', 'xin chế độ', 'enum + câu cá', 'enum + fishing'], hint: 'Việc tối thiểu trong `ModeController` là gì?' },
        { id: 'apply', label: 'Logic riêng đặt trong wiring của trò; chỉ thêm nhánh vào _on_mode_changed khi nhân vật hoặc HUD phải phản ứng khác', w: 3, any: ['wiring', '_on_mode_changed', 'gameplayroot', 'gameplay root', 'thêm nhánh', 'thêm if', 'thêm điều kiện', 'nhánh if', 'if trong', 'if + camera', 'hàm xử lý', 'chỗ xử lý', 'gameplayroot + camera', 'on mode changed', 'phản ứng theo chế độ'], hint: 'Piano và bida đang để đồng hồ, phím riêng ở đâu? Khi nào mới phải sửa `_on_mode_changed()`?' },
        { id: 'promote', label: 'Có logic vào/ra/cập nhật riêng thì cân nhắc class cho từng trạng thái', w: 4, any: ['class cho', 'lớp cho', 'class riêng', 'lớp riêng', 'class state', 'lớp state', 'state chuẩn', 'gof', 'tách thành class', 'tách thành lớp', 'chuyển sang class', 'chuyển sang lớp', 'mỗi chế độ một class', 'mỗi chế độ một lớp', 'mỗi trạng thái một class', 'mỗi trạng thái một lớp', 'thành một class', 'thành một lớp', 'thành các class', 'thành các lớp', 'tách mỗi chế độ', 'tách từng chế độ', 'mỗi + class', 'mỗi + lớp', 'từng + class', 'từng + lớp', 'tách ra class', 'tách ra lớp', 'tách lớp', 'state đầy đủ', 'state thật', 'state riêng', 'enter + exit', 'lớp + enter', 'class + enter'], hint: 'Dấu hiệu nào cho thấy enum không còn đủ?' },
      ],
      wrong: [{ any: ['không sửa file nào', 'em không cần sửa gì', 'dạ không cần sửa gì', 'không cần sửa gì cả', 'không cần sửa gì hết', 'em không phải sửa gì', 'không phải sửa gì cả', 'không phải sửa gì hết'], fix: 'Ít nhất phải sửa enum và nơi áp dụng hành vi. Nói “không sửa gì” sẽ bị bắt bẻ ngay.' }],
      model: 'Tối thiểu, em thêm một giá trị vào enum Mode; màn hình câu cá kiểm tra is_exploring, gọi request khi mở và release khi đóng. Luật chuyển trong ModeController không phải sửa. Camera, đồng hồ và phím riêng em đặt trong wiring của câu cá, như piano và bida đang làm. Chỉ khi nhân vật hay HUD phải phản ứng khác đi thì mới thêm nhánh vào _on_mode_changed của GameplayRoot. Nếu nhiều chế độ cùng có logic lúc vào, lúc ra và cập nhật riêng ở đó, em sẽ cân nhắc chuyển sang class cho từng trạng thái, tức State chuẩn.',
      memo: 'Khác công tắc thì enum, khác hành vi thì class.',
      follow: [
        { miss: 'promote', q: 'Nếu có thêm ba chế độ nữa cũng cần nhánh riêng trong `_on_mode_changed()`, hàm này sẽ ra sao và em làm gì?', points: [
          { id: 'grow', label: 'Hàm phình ra nhiều nhánh, khó sửa', w: 4, any: ['phình', 'nhiều nhánh', 'nhiều if', 'khó sửa', 'khó đọc', 'khó mở rộng', 'khó bảo trì', 'đống if', 'dễ sai', 'lỡ tay', 'dài ra', 'quá dài', 'rất dài', 'dài dòng', 'dài ngoằng', 'dài hơn', 'hàm dài', 'dài lê thê', 'rối hơn', 'rất rối', 'rối rắm', 'sẽ rối', 'khó hiểu', 'khó kiểm soát', 'to ra', 'lộn xộn', 'dễ sót', 'dễ nhầm', 'nhiều điều kiện', 'rắc rối', 'dễ gây lỗi', 'dễ lỗi', 'biết chi tiết', 'đọc lại hết', 'dễ hỏng'], hint: 'Đếm số nhánh.' },
          { id: 'cls', label: 'Tách mỗi chế độ thành một class', w: 6, any: ['thành class', 'thành lớp', 'thành một class', 'thành một lớp', 'thành các class', 'thành các lớp', 'class riêng', 'lớp riêng', 'một class', 'một lớp', 'state chuẩn', 'gof', 'đa hình', 'mỗi + class', 'mỗi + lớp', 'tách class', 'tách lớp', 'state thật'], hint: 'Pattern chuẩn đặt hành vi ở đâu?' } ],
          model: 'Hàm sẽ có nhiều nhánh, khó đọc và dễ sửa sót. Khi đó em tách mỗi chế độ thành một class có hàm vào, ra và cập nhật, theo đúng State chuẩn.' },
        { q: 'Thật ra câu cá có thể dùng luôn `MINIGAME`. Em có đồng ý không?', points: [
          { id: 'yes', label: 'Đồng ý: các minigame đang dùng chung MINIGAME, logic riêng ở wiring của trò', w: 6, any: ['dùng chung', 'wiring', 'như piano', 'như các minigame', 'dùng luôn', 'được ạ', 'hợp lý', 'em đồng ý', 'dạ đồng ý', 'cũng đồng ý', 'hoàn toàn đồng ý', 'đúng ạ', 'đều xin minigame', 'đều dùng minigame', 'cũng xài minigame', 'cũng dùng minigame', 'xin minigame', 'từng trò', 'xài chung', 'giống piano', 'như bida', 'như bóng rổ', 'cũng là minigame', 'được luôn'], hint: 'Piano, bida, bóng rổ đang dùng chế độ nào?' },
          { id: 'why', label: 'Vì với phần còn lại của game chỉ cần biết “đang bị giữ điều khiển”', w: 4, any: ['giữ điều khiển', 'khóa', 'không cần thêm', 'không phải sửa', 'đủ rồi', 'đỡ phải', 'ít sửa', 'đơn giản', 'không đi lại', 'không đi được', 'đứng yên', 'không di chuyển', 'chưa cần thêm', 'như nhau', 'chỉ cần biết', 'không quan tâm', 'khỏi thêm', 'khỏi sửa'], hint: 'Phần còn lại của game cần biết điều gì?' } ],
          model: 'Đồng ý. Piano, bida, bóng rổ đều dùng chung MINIGAME, còn logic riêng nằm trong wiring của từng trò. Phần còn lại của game chỉ cần biết điều khiển đang bị giữ, nên không cần thêm chế độ.' },
      ] },

    { id: 'sta-v6', level: 'tinh-huong', q: 'Bỏ `ModeController` đi, mỗi màn hình tự khóa nhân vật khi mở và tự mở khóa khi đóng. Có gì sai không?',
      points: [
        { id: 'bug', label: 'Màn hình đóng trước mở khóa trong khi màn hình khác còn mở', w: 4, any: ['đóng trước', 'mở khóa khi', 'mở khóa trong khi', 'mở khóa sớm', 'còn mở', 'vẫn mở', 'vẫn đang mở', 'đi được dưới', 'đi lại dưới', 'chồng nhau', 'chồng lên', 'cùng mở', 'mở cùng lúc', 'đè lên nhau', 'bật lại điều khiển', 'đè nhau', 'tắt trước', 'chưa tắt', 'bật điều khiển', 'bật lại', 'đi mất', 'hai màn hình + mở khóa', 'thoại vẫn còn', 'kia vẫn còn', 'vẫn còn đó', 'cái kia', 'thằng kia', 'màn hình kia', 'một lúc', 'cùng lúc', 'thả nhân vật', 'đóng sau'], hint: 'Hai màn hình cùng mở, một cái đóng trước thì sao?' },
        { id: 'flags', label: 'Phải thêm nhiều biến cờ, nhiều tổ hợp vô nghĩa, dễ quên', w: 3, any: ['biến cờ', 'nhiều cờ', 'cờ bool', 'bool', 'boolean', 'flag', 'tổ hợp', 'dễ quên', 'lặp lại code', 'lặp code', 'rải rác', 'mỗi nơi một kiểu', 'cái cờ', 'nhiều biến', 'đống biến', 'dễ sót', 'phải nhớ', 'các màn hình khác', 'những màn hình còn lại'], hint: 'Để sửa lỗi đó, mỗi màn hình phải nhớ thêm điều gì?' },
        { id: 'one', label: 'ModeController giữ một chế độ duy nhất và luật tập trung', w: 3, any: ['một chế độ', 'duy nhất', 'tập trung', 'một chỗ', 'một nơi', 'một biến', 'xin quyền', 'trả false', 'tại một thời điểm', 'phải xin', 'xin nó', 'quản lý chung', 'gom về', 'gom lại', 'trung tâm', 'một nguồn'], hint: 'ModeController bảo đảm điều gì?' },
      ],
      wrong: [{ any: ['không sai gì', 'không có gì sai cả', 'không có gì sai ạ', 'dạ không có gì sai', 'em thấy không có gì sai', 'và vẫn chạy đúng', 'nên vẫn chạy đúng', 'cách này vẫn chạy đúng', 'cũng không ảnh hưởng gì', 'và không ảnh hưởng gì', 'không ảnh hưởng gì cả'], fix: 'Có lỗi thật khi hai màn hình chồng nhau: cái đóng trước mở khóa cho cả hai.' }],
      model: 'Sai khi hai màn hình chồng nhau. Ví dụ hội thoại đang mở mà bản đồ cũng mở: bản đồ đóng trước sẽ mở khóa, nhân vật đi được trong khi hội thoại vẫn đang mở. Muốn sửa, mỗi màn hình phải xét thêm nhiều biến cờ của màn hình khác; bốn biến bool đã có mười sáu tổ hợp mà chỉ năm tổ hợp hợp lệ. ModeController giữ một chế độ duy nhất nên các tổ hợp vô lý không tồn tại, và luật chuyển nằm ở một chỗ.',
      memo: 'Nhiều cờ thì nhiều tổ hợp sai, một biến thì không.',
      follow: [
        { q: 'Vậy hai màn hình cùng dùng `MENU` thì `ModeController` có chặn được không?', points: [
          { id: 'no', label: 'Không: màn hình thứ hai xin MENU vẫn được true', w: 5, any: ['không chặn', 'chưa chặn', 'trả true', 'trả về true', 'vẫn true', 'vẫn được', 'dạ không', 'không ạ', 'ra true', 'cũng được chấp nhận', 'cả hai đều được', 'cả hai đều true', 'không ngăn', 'vẫn mở được', 'vẫn vào được', 'cho qua', 'lọt'], hint: '`request(MENU)` khi đang `MENU` trả gì?' },
          { id: 'own', label: 'Nó so theo giá trị, không biết ai giữ; mỗi bên tự nhớ bằng cờ như _holds_menu', w: 5, any: ['_holds_menu', 'holds_menu', 'không biết ai', 'ai đang giữ', 'ai giữ', 'tự nhớ', 'is_exploring', 'cờ riêng', 'biến riêng', 'không biết màn hình nào', 'không lưu', 'không nhớ', 'có cờ', 'tự có', 'chỉ so', 'không phân biệt', 'ai xin', 'của ai', 'màn hình nào', 'theo tên chế độ', 'so giá trị', 'so theo giá trị', 'theo giá trị', 'tên người'], hint: 'ModeController có lưu tên người giữ không?' } ],
          model: 'Không chặn được. Màn hình thứ hai xin MENU vẫn nhận true vì trùng chế độ. ModeController so theo giá trị, không biết ai đang giữ, nên từng nơi phải tự nhớ bằng cờ như _holds_menu hoặc hỏi is_exploring trước.' },
        { q: 'Tạm dừng (Pause) cũng khóa nhân vật. Sao không thêm nó vào enum `Mode`?', points: [
          { id: 'over', label: 'Pause đè lên mọi chế độ, dừng cả cây node chứ không giữ điều khiển', w: 6, any: ['dừng cả', 'dừng toàn bộ', 'cả cây', 'đè lên', 'mọi chế độ', 'bất kỳ chế độ', 'chế độ nào cũng', 'paused', 'nằm ngoài', 'dừng game', 'dừng mọi', 'bất cứ lúc nào', 'bất kỳ lúc nào', 'lúc nào cũng', 'đóng băng', 'toàn bộ game', 'giữa lúc', 'đang chơi minigame', 'dừng hết', 'toàn bộ', 'get_tree', 'đang chơi', 'mọi lúc', 'bất kỳ'], hint: 'Pause tác động lên phạm vi nào?' },
          { id: 'back', label: 'Nếu là một chế độ thì mất chế độ đang có, thoát ra không về đúng chỗ', w: 4, any: ['quay về', 'quay lại', 'trở về', 'trở lại', 'mất chế độ', 'chế độ trước', 'chế độ cũ', 'chỉ một chế độ', 'chỉ từ explore', 'về explore', 'bị từ chối', 'không nhớ', 'về lại', 'đang ở đâu', 'không biết quay'], hint: 'Đang chơi minigame mà bấm Pause rồi bỏ Pause thì phải về đâu?' } ],
          model: 'Theo thiết kế, Pause dừng cả cây node và đè lên bất kỳ chế độ nào, nên nằm ngoài enum. Nếu là một chế độ, đang chơi minigame sẽ không vào Pause được; mà có vào được thì lúc thoát cũng về EXPLORE chứ không quay lại minigame. Thực tế game chạy trực tuyến nên Pause đang tắt: Esc mở menu, tức chế độ MENU.' },
      ] },

    { id: 'sta-v7', level: 'phan-bien', kind: 'bay', q: 'Tôi thấy trong code chỉ có một danh sách tên chế độ (enum) và mấy câu if, không có class nào cho từng trạng thái. Đây đâu phải State pattern. Em nói sao?',
      points: [
        { id: 'admit', label: 'Thừa nhận: không phải State chuẩn, thiếu class trạng thái và đa hình', w: 4, any: ['thiếu thẻ', 'không có thẻ', 'không viết class', 'chỉ là cái tên', 'chỉ là một cái tên', 'biến thể', 'không phải state chuẩn', 'không phải state đầy đủ', 'chưa phải state', 'chưa đầy đủ', 'không đầy đủ', 'thiếu class', 'thiếu lớp', 'không có class', 'không có lớp', 'không có đa hình', 'không đa hình', 'thầy nói đúng', 'cô nói đúng', 'máy trạng thái', 'fsm', 'không đủ state', 'đồng ý với thầy', 'state machine', 'chưa chuẩn', 'không đúng chuẩn', 'thiếu đa hình', 'công nhận', 'em nhận', 'thiếu các', 'thiếu phần', 'còn thiếu', 'chưa đủ', 'không hoàn chỉnh', 'đúng là không'], hint: 'Nói thẳng: phần nào của cấu trúc GoF bị thiếu?' },
        { id: 'keep', label: 'Phần giữ lại: Context giữ một trạng thái, luật chuyển, hành vi đổi theo trạng thái', w: 3, any: ['luật chuyển', 'chuyển trạng thái', 'phép chuyển', 'giữ trạng thái', 'giữ chế độ', 'một trạng thái', 'một chế độ', 'cùng bài toán', 'cùng ý định', 'cùng ý tưởng', 'đổi theo trạng thái', 'đổi theo chế độ', 'theo chế độ', 'quy tắc', 'trạng thái hiện tại', 'chế độ hiện tại', 'theo trạng thái', 'theo từng chế độ', 'tinh thần', 'ý tưởng'], hint: 'Điểm nào vẫn giống ý định của State?' },
        { id: 'why', label: 'Lý do: các chế độ chỉ khác bật/tắt, thêm sáu class là thừa', w: 3, any: ['bật với tắt', 'trống trơn', 'class trống', 'sẽ trống', 'bật tắt', 'bật/tắt', 'bật hoặc tắt', 'bật hay tắt', 'đơn giản', 'ít logic', 'ít hành vi', 'quá mức', 'sáu class', 'sáu lớp', '6 class', '6 lớp', 'over-engineering', 'chưa cần', 'không có code gì riêng', 'không có gì riêng', 'để trống', 'gần như rỗng', 'khóa hay không', 'là thừa', 'sẽ thừa', 'thừa thãi', 'dư thừa', 'thì dư', 'hơi dư', 'một dòng', 'vài dòng', 'ít code', 'ít việc', 'không đáng', 'chưa đáng', 'khóa hay mở', 'khóa hoặc mở', 'cho đi hay không', 'chỉ khóa', 'cồng kềnh', 'không cần thiết', 'rỗng'], hint: 'Vì sao nhóm không viết sáu class?' },
      ],
      wrong: [
        { any: ['enum chính là class', 'enum cũng là class', 'enum cũng là lớp', 'enum chính là lớp', 'mỗi giá trị enum là một lớp', 'dạ đây là state đầy đủ', 'vẫn là state đầy đủ', 'chính là state đầy đủ', 'theo em là state đầy đủ', 'state đầy đủ ạ', 'nên đúng chuẩn gof', 'vẫn đúng chuẩn gof', 'hoàn toàn đúng chuẩn gof', 'đúng chuẩn gof hoàn toàn', 'đúng chuẩn gof rồi', 'đúng chuẩn gof ạ'], fix: 'Đừng cãi rằng đây là State đầy đủ. Enum trong GDScript chỉ là hằng số nguyên, không có hành vi. Báo cáo cũng chỉ ghi “biến thể”.' },
      ],
      model: 'Thầy nói đúng, đây không phải State chuẩn: không có interface State, không có class cho từng trạng thái và không có đa hình. Vì vậy báo cáo chỉ ghi là biến thể. Phần giữ được từ State là ModeController luôn ở đúng một chế độ, có luật chuyển rõ ràng, và phản ứng của game đổi theo chế độ. Nhóm không viết sáu class vì các chế độ chủ yếu chỉ khác nhau ở bật hay tắt điều khiển, tách ra sẽ thừa.',
      memo: 'Nhận thiếu gì, giữ được gì, vì sao dừng ở đó.',
      follow: [
        { miss: 'admit', q: 'Em nói cụ thể đi: so với State chuẩn thì thiếu những gì?', points: [
          { id: 'cls', label: 'Thiếu interface State và các ConcreteState', w: 6, any: ['interface', 'concretestate', 'concrete state', 'class state', 'lớp state', 'class trạng thái', 'lớp trạng thái', 'class cho', 'lớp cho', 'thiếu + state', 'không có interface', 'lớp cha state', 'class cha state'], hint: 'Ba vai trò chuẩn, mình có mấy?' },
          { id: 'del', label: 'Không ủy quyền qua đa hình, hành vi nằm trong if', w: 4, any: ['ủy quyền', 'đa hình', 'if', 'điều kiện', 'gameplayroot', 'nơi khác', 'nằm ngoài', 'rẽ nhánh'], hint: 'Hành vi đang nằm ở đâu?' } ],
          wrong: [{ any: ['không thiếu gì', 'có đủ interface', 'có đủ class', 'đủ hết', 'đủ cả ba'], fix: 'Có thiếu: không có interface State và không có class cho từng chế độ.' }, { any: ['ủy quyền qua đa hình', 'gọi qua đa hình', 'nhờ đa hình'], fix: 'Phần này không dùng đa hình. Phản ứng nằm trong các câu điều kiện.' }],
          model: 'Thiếu interface State và các class ConcreteState. Vì vậy Context không ủy quyền qua đa hình; hành vi nằm trong các điều kiện ở GameplayRoot.' },
        { q: 'Sách nói State khác máy trạng thái thủ tục ở chỗ trạng thái là một class. Vậy sao em vẫn xếp mục này vào chương pattern?', points: [
          { id: 'intent', label: 'Vì giải cùng bài toán, và ghi rõ là biến thể để so sánh', w: 6, any: ['cùng bài toán', 'cùng ý định', 'cùng vấn đề', 'ghi rõ', 'nói rõ', 'biến thể', 'không tính là đầy đủ', 'không nhận là', 'cùng một vấn đề', 'không nói đây là', 'cùng động cơ', 'bài toán giống', 'ý tưởng', 'tinh thần', 'có ghi', 'cùng một bài'], hint: 'Báo cáo xếp mức độ nào?' },
          { id: 'path', label: 'Có đường nâng lên State chuẩn khi cần', w: 4, any: ['khi cần', 'sau này', 'tiềm năng', 'mở rộng', 'chuyển sang', 'refactor', 'khi có logic', 'khi mỗi', 'nâng lên', 'nâng cấp', 'đường nâng', 'sẽ nâng', 'nâng thành', 'về sau', 'tương lai', 'phát triển', 'chuyển qua', 'chuyển thành', 'bước kế tiếp', 'đổi thành', 'đổi sang', 'phức tạp lên', 'phức tạp hơn'], hint: 'Nếu mỗi chế độ có nhiều việc riêng thì em làm gì?' } ],
          wrong: [{ any: ['là state đầy đủ', 'đúng chuẩn gof', 'là state chuẩn'], fix: 'Đây chỉ là biến thể, báo cáo cũng ghi như vậy.' }, { any: ['sau này không cần', 'sau này cũng không cần', 'không bao giờ cần'], fix: 'Khi mỗi chế độ có nhiều việc riêng thì nên nâng lên State chuẩn.' }],
          model: 'Vì nó giải cùng bài toán hành vi theo trạng thái, và báo cáo ghi rõ là biến thể chứ không nhận là State đầy đủ. Mục 7.3.3 cũng nêu State dạng lớp là hướng nâng lên khi mỗi chế độ có logic riêng.' },
      ] },

    { id: 'sta-v8', level: 'phan-bien', s: 'apply', q: 'Quy ước PD-006 của nhóm nói quá 4 trạng thái thì chuyển sang State kiểu GoF. `ModeController` có 6. Nhóm tự vi phạm quy ước của mình?',
      points: [
        { id: 'scope', label: 'PD-006 nói về NPC, và NPC chỉ có hai trạng thái', w: 4, any: ['cho npc', 'về npc', 'của npc', 'npc chỉ', 'npc + hai trạng thái', 'npc + 2 trạng thái', 'npc có hai', 'npc + không phải modecontroller', 'npc + hai', 'npc + 2'], hint: 'PD-006 viết cho đối tượng nào?' },
        { id: 'thin', label: 'Các chế độ ít logic riêng, chủ yếu bật/tắt', w: 3, any: ['bật tắt', 'bật/tắt', 'bật hoặc tắt', 'bật hay tắt', 'ít logic', 'ít hành vi', 'không có logic riêng', 'chưa có logic riêng', 'chưa có hành vi riêng', 'gần giống nhau', 'chỉ khác nhau', 'chỉ hỏi', 'có phải explore', 'đơn giản', 'so với explore', 'khóa hay không', 'không có gì riêng', 'không có gì khác', 'gần như rỗng', 'chỉ khóa', 'ít code', 'một dòng', 'vài dòng', 'ít việc', 'khóa hay mở', 'khóa hoặc mở', 'khóa mở', 'cho đi', 'gần như giống', 'không khác nhau'], hint: 'Đọc hàm: các chế độ khác nhau ở bao nhiêu dòng?' },
        { id: 'when', label: 'Nêu ngưỡng: khi chế độ có logic vào/ra/cập nhật riêng thì nâng', w: 3, any: ['khi mỗi', 'khi có logic', 'khi chế độ', 'nếu mỗi', 'nếu có logic', 'nếu chế độ', 'logic vào', 'enter', 'lúc vào', 'sẽ chuyển', 'sẽ nâng', 'sẽ tách', 'nên chuyển', 'cân nhắc', 'khi từng', 'khi nào', 'nếu sau này', 'mới tách', 'sẽ đổi', 'đổi sang class', 'tách class', 'chuyển sang class', 'chừng nào', 'đến lúc', 'khi + class', 'nếu + class', 'khi + lớp riêng'], hint: 'Khi nào em sẽ đổi quyết định?' },
      ],
      wrong: [{ any: ['npc có sáu', 'npc có 6', 'pd-006 áp dụng cho modecontroller', 'pd-006 nói về modecontroller'], fix: 'PD-006 viết cho NPC, và NPC có hai trạng thái. `ModeController` theo PD-033 và PD-044.' }],
      model: 'Thưa thầy, PD-006 viết cho NPC, mà NPC chỉ có hai trạng thái IDLE và TALKING. ModeController theo quyết định riêng là PD-033 và PD-044. Dù vậy câu hỏi vẫn đáng xét. Em nhìn vào lượng logic hơn là số đếm: trong hàm này hầu hết dòng chỉ hỏi có phải EXPLORE không, chỉ hội thoại và bản đồ có thêm một nhánh nhỏ, nên sáu class sẽ gần như rỗng. Khi mỗi chế độ có logic lúc vào và lúc ra riêng, nhóm nên chuyển sang class.',
      memo: 'Đúng đối tượng, đếm logic, nêu ngưỡng.',
      follow: [
        { miss: 'when', q: 'Vậy dấu hiệu cụ thể nào khiến em viết lại bằng class?', points: [
          { id: 'sig', label: 'Mỗi chế độ có logic vào, ra hoặc cập nhật riêng; nhiều nhánh theo chế độ', w: 10, any: ['logic riêng', 'hành vi riêng', 'lúc vào', 'enter', 'nhiều nhánh', 'nhiều if', 'cập nhật riêng', 'xử lý riêng', 'nhiều nơi', 'lặp lại', 'code riêng', 'rẽ nhánh', 'lúc bắt đầu', 'lúc ra', 'lúc thoát', 'đích danh', 'việc khác nhau', 'việc riêng', 'mở lên', 'lúc mở', 'lúc đóng', 'bao nhiêu nhánh', 'bị chép', 'tên chế độ', 'exit', 'mỗi chế độ + khác', 'mỗi chế độ + riêng', 'nhiều elif', 'vòng đời', 'ra khỏi', 'mỗi frame', 'theo tên từng', 'nhiều chỗ', 'thêm nhánh', 'bị xé lẻ', 'phân tán'], hint: 'Nghĩ tới số nhánh theo tên chế độ.' } ],
          model: 'Khi mỗi chế độ có logic lúc vào, lúc ra hoặc cập nhật riêng, làm hàm này có nhiều nhánh theo tên chế độ, hoặc cùng một phép rẽ nhánh lặp lại ở nhiều nơi. Hiện CampusAudio đã có một chỗ rẽ nhánh như vậy, nên nhóm cần theo dõi.' },
        { q: 'Em chắc cả 6 chế độ đều đang được dùng không?', points: [
          { id: 'photo', label: 'PHOTO có trong enum nhưng không nơi nào xin', w: 7, any: ['photo', 'chụp ảnh'], hint: 'Tìm từng tên trong mã nguồn.' },
          { id: 'five', label: 'Thực tế dùng năm chế độ', w: 3, any: ['năm chế độ', '5 chế độ', 'năm giá trị', '5 giá trị', 'chỉ 5', 'không dùng', 'chưa dùng', 'không nơi nào', 'có năm', 'còn năm', 'năm cái', '5 cái', 'chưa chỗ nào', 'không chỗ nào', 'không ai gọi', 'không có màn hình nào', 'code thừa', 'chỉ năm chế độ', 'chỉ năm cái', 'bị thừa', 'giá trị thừa', 'dư một', 'không xài', 'không ai', 'chưa ai', 'không có chỗ', 'để dành', 'không thấy + gọi'], hint: 'Còn lại mấy chế độ?' } ],
          model: 'Không ạ. PHOTO có trong enum nhưng không nơi nào trong code gọi request với nó. Thực tế đang dùng năm chế độ.' },
      ] },
  ],

  cheat: {
    say: 'Chế độ điều khiển của người chơi. `ModeController` giữ chế độ và luật chuyển, `GameplayRoot` khóa hoặc mở nhân vật. Đây là **biến thể**: enum `Mode` thay cho các class trạng thái. Lý do dùng trong game: chỉ một nơi giữ chế độ, nên bản đồ và hội thoại không giành nhau khóa nhân vật.',
    keys: ['Chỉ vào chế độ khác từ `EXPLORE`; đóng lại thì về `EXPLORE`', '`request()` trả bool; xin lại đúng chế độ đang giữ vẫn true', '`release(mode)` bỏ qua lời trả không đúng chế độ hiện tại', 'Pause nằm ngoài enum; trong game trực tuyến nó đang tắt, Esc mở `MENU`'],
    admit: 'Hành vi nằm trong điều kiện, không đa hình; `PHOTO` không được dùng; còn cờ `_transition_locked` ở ngoài.',
    trap: '“Chỉ có enum, đâu phải State?” → Nhận ngay là biến thể, thiếu class cho từng trạng thái. Vẫn giữ ý chính: đúng một chế độ, có luật chuyển. Sáu class là thừa vì các chế độ gần như chỉ khác ở khóa hay mở nhân vật.',
  },
};
