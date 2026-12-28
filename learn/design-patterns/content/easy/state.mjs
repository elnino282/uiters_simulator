// Lớp dành cho người mới của bài State.
export default {
  short: 'Cùng một nút bấm, lúc này máy làm thế này, lúc khác lại làm thế khác. Mỗi “lúc” có một class riêng, ghi rõ khi đó phải làm gì.',

  life: {
    scenes: [
      { h: 'Một nút, nhiều phản ứng', t: 'Máy giặt có nút Start và cái cửa. Đang nghỉ: bấm Start thì chạy, kéo cửa thì mở. Đang giặt: bấm Start thì tạm dừng, kéo cửa thì khóa.' },
      { h: 'Tờ luật rối dần', t: 'Bạn viết luật lên giấy. Mục Start và mục cửa đều phải hỏi: máy đang nghỉ hay đang giặt? Thêm lúc sấy, bạn quên sửa mục cửa. Đang sấy mà cửa vẫn mở.' },
      { h: 'Mỗi lúc một tấm thẻ', t: 'Lúc nghỉ dùng một thẻ, lúc giặt dùng thẻ khác. Mỗi thẻ ghi: bấm Start thì sao, kéo cửa thì sao, khi nào đổi thẻ. Máy cài thẻ nào thì làm theo thẻ đó.' },
    ],
    map: [
      ['Máy giặt', 'Giữ một thẻ và làm theo thẻ đó', 'Context'],
      ['Mẫu thẻ in sẵn hai mục: Start, cửa', 'Quy định thẻ nào cũng phải ghi đủ hai mục', 'State (interface)'],
      ['Thẻ Đang nghỉ, Đang giặt, Tạm dừng', 'Mỗi thẻ ghi cách phản ứng của một “lúc”. Từ đây “lúc” gọi là **trạng thái**', 'ConcreteState'],
      ['Đổi sang thẻ khác', 'Máy chuyển từ trạng thái này sang trạng thái khác', 'Chuyển trạng thái (transition)'],
    ],
    ask: { q: 'Máy có thêm lúc sấy. Theo cách dùng thẻ, bạn làm gì?', options: [
      { t: 'Ghi thêm “nếu đang sấy” vào mọi thẻ cũ', why: 'Mỗi thẻ chỉ nói về một lúc. Thẻ Đang giặt không cần biết lúc sấy thì cửa ra sao.' },
      { t: 'Dặn người dùng đừng kéo cửa lúc đang sấy', why: 'Người dùng chỉ biết kéo cửa. Nhớ luật là việc của máy.' },
      { t: 'Làm thẻ Đang sấy, rồi ghi vào thẻ cũ khi nào thì đổi sang nó', ok: true, why: 'Thẻ mới ghi đủ cả Start lẫn cửa. Chỉ thẻ nào dẫn tới lúc sấy mới phải sửa thêm một dòng.' } ] },
  },

  // Ý chính của `before` và `after`, mỗi bên tối đa 12 dòng, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class Washer {
  String state = "idle";

  void pressStart() { … }
  void openDoor() {
    if (state.equals("running"))
      System.out.println("Bíp! Cửa khóa");
    else System.out.println("Cửa mở");
  }
}`,
      hot: ['if (state.equals("running"))', 'else System.out'],
      say: 'Kéo cửa thì phải hỏi: máy đang giặt không? Nút Start cũng phải hỏi như vậy. Thêm lúc sấy mà quên sửa chỗ này thì cửa mở nhầm.',
    },
    after: {
      code: `class Washer {
  private WashState state = new Idle(); // Đang nghỉ
  void openDoor() { state.openDoor(this); }
}
class Running implements WashState { // Đang giặt
  public void openDoor(Washer w) {
    System.out.println("Bíp! Cửa khóa");
  }
  public void pressStart(Washer w) {
    w.setState(new Paused()); // Tạm dừng
  }
}`,
      hot: ['state.openDoor(this)', 'w.setState(new Paused())'],
      say: '`WashState` là mẫu thẻ chung, `state` là thẻ đang cài. Kéo cửa thì máy hỏi thẻ đó, kèm `this` là chính cái máy. Thẻ gọi máy là `w` và bảo `w` đổi thẻ.',
    },
    key: 'Mỗi “lúc” gọi là một trạng thái, nằm trong một class riêng. Máy làm theo thẻ đang cài. Chuyển trạng thái là đổi thẻ.',
  },

  cast: {
    boxes: [
      { story: 'Máy giặt', does: 'Luôn cài một thẻ. Có người bấm nút hay kéo cửa thì hỏi thẻ đó.', role: 'Context' },
      { story: 'Mẫu thẻ chung', does: 'Là một interface. Thẻ nào cũng phải ghi: bấm Start thì sao, kéo cửa thì sao.', role: 'State' },
      { story: 'Từng tấm thẻ', does: 'Mỗi thẻ là một trạng thái: Đang nghỉ, Đang giặt, Tạm dừng.', role: 'ConcreteState' },
    ],
    links: ['chỉ biết', 'được dùng cho'],
    note: 'Người dùng chỉ bấm nút, không chọn thẻ. Thẻ đang cài quyết định đổi sang thẻ nào. Cũng có khi chính cái máy giữ luật đổi thẻ, như trong game.',
  },

  when: {
    signs: ['Cùng một thao tác, lúc này ra kết quả này, lúc khác ra kết quả khác.', 'Nhiều hàm cùng phải dùng `if` để hỏi “đang ở trạng thái nào”.', 'Có luật: đang ở trạng thái này thì được sang trạng thái nào.'],
    why: 'Vì mọi phản ứng của một trạng thái được gom vào một class. Thêm trạng thái thì viết class mới và sửa trạng thái nào chuyển sang nó, không phải dò lại từng hàm.',
    pros: ['Đọc một class là biết lúc đó máy làm gì.', 'Hết cảnh hàm nào cũng `if` theo trạng thái.'],
    cons: ['Nhiều class hơn.', 'Thêm một nút mới, ví dụ Hẹn giờ, thì phải sửa mọi thẻ.'],
    not: 'Các trạng thái ít và chỉ khác nhau chút xíu. Khi đó một danh sách tên cố định (enum) với vài câu `if` là đủ.',
  },

  versus: 'strategy',

  before: {
    code: `class Washer {
  String state = "idle";

  void pressStart() {
    if (state.equals("idle")) state = "running";
    else if (state.equals("running")) state = "paused";
    else if (state.equals("paused")) state = "running";
  }
  void openDoor() {
    if (state.equals("running"))
      System.out.println("Bíp! Cửa khóa");
    else
      System.out.println("Cửa mở");
  }
  void startDrying() { state = "drying"; }  // mới thêm
}

class Main {
  public static void main(String[] args) {
    Washer m = new Washer();
    m.pressStart();
    m.openDoor();     // lúc đang giặt
    m.startDrying();
    m.openDoor();     // lúc đang sấy
  }
}`,
    read: [
      { at: 'String state = "idle";', say: 'Máy nhớ mình đang ở lúc nào bằng một chữ. `idle` là đang nghỉ, `running` là đang giặt, `paused` là tạm dừng.' },
      { at: 'void pressStart()', to: '}', say: 'Mục “nút Start” của tờ luật. Mỗi lúc là một câu `if`.' },
      { at: 'void openDoor()', to: 'println("Cửa mở")', say: 'Mục “cửa”. Lại phải hỏi máy đang ở lúc nào. Đang giặt thì khóa, mọi lúc khác thì mở.' },
      { at: 'void startDrying()', say: 'Phần mới thêm: giặt xong thì sấy. `drying` là đang sấy. Người viết quên sửa `openDoor()`.' },
    ],
    run: [
      { at: 'new Washer()', say: 'Có một máy giặt, đang nghỉ.', vars: { 'm.state': '"idle"' } },
      { at: 'if (state.equals("idle"))', say: '`m.pressStart()` chạy vào đây. Máy đang nghỉ nên chuyển sang giặt.', vars: { 'm.state': '"running"' } },
      { at: 'println("Bíp! Cửa khóa")', say: 'Kéo cửa lúc đang giặt. Máy kêu bíp và giữ khóa. Đúng.', out: 'Bíp! Cửa khóa' },
      { at: 'void startDrying()', say: 'Giặt xong, máy chuyển sang sấy.', vars: { 'm.state': '"drying"' } },
      { at: '    if (state.equals("running"))', say: 'Kéo cửa lần nữa. Câu `if` này chỉ hỏi “có đang giặt không”. Không, nên máy nhảy xuống `else`.' },
      { at: 'println("Cửa mở")', say: 'Cửa mở giữa lúc đang sấy. Máy không báo lỗi gì. Mỗi lần thêm một lúc mới, bạn phải tự nhớ mở từng phương thức ra sửa.', out: 'Cửa mở' },
    ],
  },

  after: {
    code: `interface WashState {
  void pressStart(Washer w);
  void openDoor(Washer w);
}
class Idle implements WashState {
  public void pressStart(Washer w) {
    w.setState(new Running());
  }
  public void openDoor(Washer w) {
    System.out.println("Cửa mở");
  }
}
class Running implements WashState {
  public void pressStart(Washer w) {
    w.setState(new Paused());
  }
  public void openDoor(Washer w) {
    System.out.println("Bíp! Cửa khóa");
  }
}
class Paused implements WashState {
  public void pressStart(Washer w) {
    w.setState(new Running());
  }
  public void openDoor(Washer w) {
    System.out.println("Cửa mở");
  }
}

class Washer {
  private WashState state = new Idle();
  void setState(WashState s) { state = s; }
  void pressStart() { state.pressStart(this); }
  void openDoor() { state.openDoor(this); }
}

class Main {
  public static void main(String[] args) {
    Washer m = new Washer();
    m.pressStart();
    m.openDoor();     // lúc đang giặt
    m.pressStart();
    m.openDoor();     // lúc tạm dừng
  }
}`,
    read: [
      { at: 'interface WashState {', to: '}', say: 'Mẫu thẻ in sẵn hai mục. Thẻ nào cũng phải ghi: bấm Start thì sao, kéo cửa thì sao. `w` là cái máy đang cài thẻ này.' },
      { at: 'class Idle', to: 'println("Cửa mở")', say: 'Thẻ Đang nghỉ. Bấm Start thì bảo máy `w` đổi sang thẻ `Running`. Kéo cửa thì mở; việc này chưa cần dùng tới `w`.' },
      { at: 'class Running', to: 'println("Bíp! Cửa khóa")', say: 'Thẻ Đang giặt. Vẫn hai mục đó, nhưng trả lời khác. Muốn biết lúc giặt máy làm gì, chỉ cần đọc class này.' },
      { at: 'class Paused', to: 'println("Cửa mở")', say: 'Thẻ Tạm dừng. Bấm Start thì quay lại thẻ `Running`.' },
      { at: 'private WashState state', say: 'Chỗ cài thẻ trên máy. Máy mới tạo ra thì cài thẻ `Idle`.' },
      { at: 'void setState', say: 'Bỏ thẻ cũ, cài thẻ mới.' },
      { at: 'void pressStart() {', to: 'void openDoor() {', say: 'Hai dòng quan trọng nhất. Máy không tự xử lý mà hỏi thẻ đang cài. `this` nghĩa là “chính cái máy này”, đưa cho thẻ để thẻ đổi được thẻ trên máy.' },
    ],
    run: [
      { at: 'new Washer()', say: 'Có một máy giặt, đang cài thẻ `Idle`.', vars: { 'm.state': 'thẻ Idle' } },
      { at: 'state.pressStart(this)', say: '`m.pressStart()` chạy vào đây. Máy hỏi thẻ đang cài: bấm Start thì sao?' },
      { at: 'w.setState(new Running())', say: 'Thẻ `Idle` trả lời: đổi sang thẻ `Running`.', vars: { 'm.state': 'thẻ Running' } },
      { at: 'state.openDoor(this)', say: 'Kéo cửa. Máy lại hỏi thẻ đang cài. Bây giờ là thẻ `Running`.' },
      { at: 'println("Bíp! Cửa khóa")', say: 'Thẻ `Running` trả lời: kêu bíp, không mở.', out: 'Bíp! Cửa khóa' },
      { at: 'state.pressStart(this)', say: 'Bấm Start lần hai. Vẫn đúng dòng code của lần một.' },
      { at: 'w.setState(new Paused())', say: 'Nhưng lần này thẻ `Running` trả lời: đổi sang thẻ `Paused`. Cùng một lời gọi, class khác chạy: đó là đa hình.', vars: { 'm.state': 'thẻ Paused' } },
      { at: '// lúc tạm dừng', say: 'Kéo cửa lần hai. Máy hỏi thẻ đang cài là `Paused`. `openDoor` của thẻ này in ra “Cửa mở”.', out: 'Cửa mở' },
      { at: 'void openDoor(Washer w);', say: 'Giờ thêm lúc sấy thì viết class `Drying`. Interface bắt nó phải có `openDoor`. Bạn quên thì Java báo lỗi ngay khi biên dịch, không đợi tới lúc cửa mở nhầm.' },
    ],
  },

  game: {
    plain: 'Đang dạo trong trường thì bấm phím là nhân vật đi, bấm E là nói chuyện với người đứng gần. Đang nói chuyện, xem bản đồ hay mở menu thì nhân vật phải đứng yên. Game luôn nhớ bạn đang ở **chế độ** nào.',
    bridge: [
      ['Máy giặt', '`Washer`', 'Class `ModeController`: nhớ game đang ở chế độ nào và giữ luật đổi chế độ'],
      ['Từng “lúc” của máy', '`Idle`, `Running`, `Paused`', 'Sáu chế độ, như đi lại (`EXPLORE`), nói chuyện (`DIALOGUE`), xem bản đồ (`MAP`), mở menu (`MENU`)'],
      ['Luật đổi thẻ', '`setState(…)`', 'Chỉ từ `EXPLORE` mới sang được chế độ khác. Đóng màn hình thì quay về `EXPLORE`. Đang nói chuyện mà đòi mở bản đồ thì bị từ chối'],
      ['Máy làm theo thẻ', '`state.openDoor(this)`', 'Chế độ vừa đổi thì class `GameplayRoot` khóa nhân vật lại hoặc mở khóa cho đi'],
      ['Phản ứng ghi trên thẻ', 'Nằm trong class của từng trạng thái', '**Khác ở đây**: không có thẻ nào. Chế độ chỉ là một cái tên trong danh sách `enum Mode`, còn phản ứng chủ yếu viết bằng câu điều kiện trong `GameplayRoot`'],
    ],
    read: {
      enumMode: [
        { line: 8, has: 'enum Mode', t: 'Danh sách sáu cái tên. Đây là chỗ State chuẩn sẽ viết sáu class.' },
        { line: 10, has: 'signal mode_changed', t: 'Khai báo cái chuông `mode_changed`, để báo khi chế độ vừa đổi.' },
        { line: 12, has: 'var _mode', t: 'Biến nhớ chế độ hiện tại. Vào game là `EXPLORE`, tức là được đi lại.' },
      ],
      request: [
        { line: 25, has: 'func request', t: 'Màn hình nào muốn mở thì gọi hàm này để xin. `-> bool` nghĩa là trả lời được hoặc không.' },
        { line: 26, has: 'if mode == _mode', t: 'Xin đúng chế độ đang có thì đồng ý luôn, không phải đổi gì.' },
        { line: 30, has: '_mode = mode', t: 'Xuống được tới đây tức là đang ở `EXPLORE`. Đổi sang chế độ mới.' },
        { line: 31, has: 'mode_changed.emit', t: 'Rung chuông, kèm theo tên chế độ mới.' },
      ],
      apply: [
        { line: 329, has: 'func _on_mode_changed', t: 'Hàm này chạy mỗi khi chuông `mode_changed` reo.' },
        { line: 330, has: 'var exploring', t: '`exploring` là đúng khi đang ở `EXPLORE` và game không bận chuyển sang nơi khác.' },
        { line: 340, has: 'set_controls_enabled(exploring)', t: 'Đúng thì nhân vật nghe phím di chuyển. Sai thì nhân vật đứng yên.' },
        { line: 341, has: 'detector.enabled', t: 'Bộ dò tìm người và đồ vật ở gần để bấm E. Nó cũng bật tắt theo.' },
      ],
      overlay: [
        { line: 28, has: 'view.visibility_changed', t: '`view` là màn hình bản đồ. Mỗi khi nó hiện ra hay ẩn đi, đoạn code thụt vào bên dưới sẽ chạy.' },
        { line: 30, has: 'modes.release(mode)', t: 'Vừa ẩn đi thì trả lại chế độ.' },
        { line: 31, has: 'elif not modes.request(mode)', t: 'Vừa hiện ra thì xin chế độ. `elif` là `else if` của Java.' },
        { line: 32, has: 'view.hide()', t: 'Xin không được thì ẩn lại ngay.' },
        { line: 36, has: 'func hold_while_open', t: 'Cách nối thứ hai, cho màn hình tự báo lúc mở và lúc đóng, như khung đọc biển báo.' },
      ],
    },
    good: 'Chỉ một nơi giữ chế độ, nên bản đồ và minigame không giành nhau điều khiển. Minigame mới chỉ cần xin lúc mở và trả lúc đóng.',
    bad: 'Mỗi màn hình tự khóa và tự mở khóa nhân vật. Hai màn hình chồng lên nhau, cái đóng trước đã mở khóa. Nhân vật đi lại được trong khi cái kia vẫn đang mở.',
    weak: 'Đây chỉ là **biến thể**: mỗi chế độ là một cái tên, không có class riêng. Các chế độ gần như chỉ khác ở khóa hay mở nhân vật, nên nhóm thấy viết sáu class là thừa.',
  },

  start: 'Giống như cửa tự động ở siêu thị. Vẫn là một người bước tới. Trong giờ mở cửa thì…, còn hết giờ thì…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'sta-v1', text: 'State dùng khi một object [[phản ứng khác nhau]] tùy trạng thái. Mỗi trạng thái được viết thành [[một class riêng]], tất cả theo chung [[một interface]]. Context [[giữ trạng thái hiện tại]] và nhờ nó trả lời giúp. Chuyển trạng thái là Context [[đổi sang giữ object khác]].', extra: ['chụp lại dữ liệu', 'kế thừa Context'] },
    { id: 'sta-v9', text: 'Em dùng ý tưởng của State vì cùng một phím mà game phản ứng [[tùy chế độ]]. Nếu mỗi màn hình [[tự khóa và mở khóa]] nhân vật, cái [[đóng trước]] sẽ mở khóa trong khi cái kia [[vẫn đang mở]]. Vì vậy em để [[một nơi duy nhất]] giữ chế độ, màn hình nào muốn mở cũng phải xin.', extra: ['từng màn hình', 'tùy điểm số'] },
    { id: 'sta-v3', text: 'Trong game, State nằm ở [[chế độ điều khiển]] của người chơi: chỉ EXPLORE mới được đi lại. Context là [[ModeController]]. Trạng thái là các giá trị của [[enum Mode]]. Khi chế độ đổi, [[GameplayRoot]] khóa hoặc mở nhân vật. Vì không có class cho từng trạng thái nên đây chỉ là [[biến thể]].', extra: ['ServerScores', 'State đầy đủ'] },
    { id: 'sta-v2', text: 'Hai pattern có code giống nhau nhưng khác [[mục đích]]. Với State, có [[luật chuyển]]: máy đang nghỉ, bấm Start thì [[sang trạng thái]] đang giặt. Với Strategy, [[bên ngoài chọn]] một cách làm, còn các cách làm [[không biết nhau]].', extra: ['số lượng class', 'kế thừa'] },
  ],
};
