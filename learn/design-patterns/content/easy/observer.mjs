// Lớp dành cho người mới của bài Observer. Cấu trúc và giọng văn theo bài mẫu strategy.mjs.
export default {
  short: 'Một nơi có tin mới thì báo cho tất cả những ai đã đăng ký. Nơi báo tin không cần biết họ là ai.',

  life: {
    scenes: [
      { h: 'Một đơn hàng, một người chờ', t: 'Bạn làm ở shop online và lo một đơn hàng. Đơn đi tới đâu, bạn nhắn cho khách tới đó. Chỉ một người chờ tin nên rất dễ.' },
      { h: 'Nhiều người cùng muốn biết', t: 'Chủ shop cũng muốn được báo, rồi tới kho. Khách lại bảo đừng nhắn nữa. Mỗi lần đơn đổi, bạn phải tự nhớ báo cho ai. Rất dễ quên một người.' },
      { h: 'Nút Theo dõi', t: 'Đơn hàng giờ có một trang trên điện thoại. Ai cần tin thì bấm Theo dõi, hết cần thì bỏ. Đơn vừa đổi, trang đó báo cho mọi người trong danh sách.' },
    ],
    map: [
      ['Hai nút Theo dõi, Bỏ theo dõi', 'Cho mọi người vào và ra danh sách', 'Subject (interface)'],
      ['Đơn hàng', 'Đổi trạng thái rồi báo cho cả danh sách', 'ConcreteSubject'],
      ['Kiểu nhận tin chung', 'Ai theo dõi cũng nhận tin theo một kiểu giống nhau', 'Observer (interface)'],
      ['Khách, chủ shop', 'Nhận tin rồi tự làm việc của mình', 'ConcreteObserver'],
    ],
    ask: { q: 'Kho cũng muốn biết mỗi khi đơn đổi trạng thái. Theo cách mới thì làm gì?', options: [
      { t: 'Bạn ghi vào sổ: “nhớ gọi thêm cho kho”', why: 'Đó là cách cũ. Thêm một người là bạn phải nhớ thêm một việc, và dễ quên.' },
      { t: 'Kho cứ mười phút gọi hỏi bạn một lần', why: 'Hỏi hoài mà phần lớn là chưa có gì mới. Theo cách mới, có tin thì kho được báo.' },
      { t: 'Kho bấm Theo dõi trên trang của đơn hàng', ok: true, why: 'Kho tự vào danh sách. Đơn hàng và những người khác không phải đổi gì. Đây chính là ý của Observer.' } ] },
  },

  // Ý chính của `before` và `after`, mỗi bên tối đa 12 dòng, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class Shipment {
  SmsNotice sms = new SmsNotice();
  ShopBoard board = new ShopBoard();
  String status;

  void setStatus(String s) {
    status = s;
    sms.send(s);
    board.write(s);
  }
}`,
      hot: ['sms.send(s);', 'board.write(s);'],
      say: '`Shipment` là đơn hàng. Mỗi nơi cần báo là một dòng viết sẵn: nhắn khách, ghi bảng của shop. Kho muốn biết hay khách muốn tắt tin đều phải sửa nó.',
    },
    after: {
      code: `class Shipment implements StatusSource { // nơi có tin
  List<StatusListener> listeners = new ArrayList<>();
  String status;

  public void subscribe(StatusListener l) { … }
  void setStatus(String s) {
    status = s;
    for (StatusListener l : listeners) {
      l.onStatus(s);
    }
  }
}`,
      hot: ['for (StatusListener l', 'l.onStatus(s);'],
      say: '`listeners` là danh sách người theo dõi. Muốn vào đó thì class phải theo kiểu chung `StatusListener`, tức là có `onStatus`. `subscribe` là nút Theo dõi. Đơn vừa đổi thì gọi `onStatus` của từng người.',
    },
    key: 'Nơi có tin chỉ giữ một danh sách và báo cho cả danh sách. Ai cần tin thì tự vào, hết cần thì tự ra.',
  },

  cast: {
    boxes: [
      { story: 'Trang đơn hàng', does: 'Giữ danh sách người theo dõi. Đơn vừa đổi thì báo cho cả danh sách.', role: 'Subject' },
      { story: 'Người theo dõi', does: 'Kiểu chung (interface). Ai theo dõi cũng phải có một phương thức để nhận tin “đơn vừa đổi”.', role: 'Observer' },
      { story: 'Khách, chủ shop', does: 'Những người theo dõi cụ thể. Nhận tin rồi tự lo: khách đọc tin, chủ shop ghi lên bảng.', role: 'ConcreteObserver' },
    ],
    links: ['báo cho', 'có thể là'],
    note: 'Bấm Theo dõi gọi là đăng ký, bỏ theo dõi là hủy đăng ký. Trang đơn hàng không cần biết ai đã đăng ký, hay họ làm gì với tin.',
  },

  when: {
    signs: ['Một thứ thay đổi thì nhiều nơi khác phải đổi theo.', 'Những nơi cần biết hay được thêm vào hoặc bớt đi.'],
    why: 'Vì nơi có tin chỉ lo báo tin, không phải nhớ tên từng bên nghe. Thêm hay bớt một bên nghe không động tới nó.',
    pros: ['Thêm bớt bên nghe được ngay lúc chương trình đang chạy.', 'Chưa có ai nghe thì nơi phát tin vẫn chạy bình thường.'],
    cons: ['Nhìn chỗ phát tin không thấy ai sẽ chạy, nên khó lần theo code.', 'Quên hủy đăng ký thì bên nghe cũ vẫn bị gọi.'],
    not: 'Chỉ có đúng một nơi cần biết và gần như không thêm. Hoặc các việc phải chạy đúng thứ tự, vì Observer không hứa ai được báo trước. Khi đó cứ gọi thẳng.',
  },

  versus: 'mediator',

  before: {
    code: `class SmsNotice {
  void send(String s) {
    System.out.println("SMS: " + s);
  }
}
class ShopBoard {
  void write(String s) {
    System.out.println("Bảng: " + s);
  }
}

class Shipment {
  SmsNotice sms = new SmsNotice();
  ShopBoard board = new ShopBoard();
  String status;

  void setStatus(String s) {
    status = s;
    sms.send(s);
    board.write(s);
  }
}

class Main {
  public static void main(String[] args) {
    Shipment box = new Shipment();
    box.setStatus("đang giao");
    // Khách bảo: đừng nhắn SMS nữa
    box.setStatus("đã giao");
  }
}`,
    read: [
      { at: 'class SmsNotice {', to: 'println("SMS: "', say: 'Nơi nhắn tin cho khách. Để dễ thử, ở đây chỉ in chữ ra màn hình.' },
      { at: 'class ShopBoard {', to: 'println("Bảng: "', say: 'Cái bảng của chủ shop. Phương thức của nó tên là `write`, không phải `send`.' },
      { at: 'SmsNotice sms =', to: 'String status;', say: 'Đơn hàng tự tạo và giữ đích danh từng nơi cần báo, cùng với trạng thái của mình.' },
      { at: 'void setStatus', to: 'board.write(s);', say: 'Trạng thái đổi thì gọi từng nơi một. Mỗi nơi cần báo là một dòng viết sẵn ở đây.' },
    ],
    run: [
      { at: 'new Shipment()', say: 'Tạo một đơn hàng. Nó tự tạo luôn hai nơi cần báo.', vars: { 'box.sms': 'SmsNotice', 'box.board': 'ShopBoard' } },
      { at: 'status = s;', say: '`box.setStatus("đang giao")` chạy vào đây. Đơn hàng ghi trạng thái mới.', vars: { 'box.status': '"đang giao"' } },
      { at: 'sms.send(s);', say: 'Nhắn cho khách.', out: 'SMS: đang giao' },
      { at: 'board.write(s);', say: 'Ghi lên bảng của shop. Tới đây vẫn ổn.', out: 'Bảng: đang giao' },
      { at: '// Khách bảo', say: 'Khách không muốn nhận SMS nữa. Nhưng `Shipment` không có chỗ nào để tắt. Dòng này chỉ là ghi chú, máy bỏ qua.' },
      { at: 'status = s;', say: 'Đơn hàng đổi trạng thái lần nữa.', vars: { 'box.status': '"đã giao"' } },
      { at: 'sms.send(s);', say: 'Khách vẫn bị nhắn, vì dòng gọi này đã viết cứng trong code.', out: 'SMS: đã giao' },
      { at: 'board.write(s);', say: 'Muốn tắt SMS, hay báo thêm cho kho, đều phải mở `Shipment` ra sửa.', out: 'Bảng: đã giao' },
    ],
  },

  after: {
    code: `interface StatusListener { void onStatus(String s); }
interface StatusSource {
  void subscribe(StatusListener l);
  void unsubscribe(StatusListener l);
}
class Shipment implements StatusSource {
  List<StatusListener> listeners = new ArrayList<>();
  String status;

  public void subscribe(StatusListener l) {
    listeners.add(l);
  }
  public void unsubscribe(StatusListener l) {
    listeners.remove(l);
  }
  void setStatus(String s) {
    status = s;
    for (StatusListener l : listeners) {
      l.onStatus(s);
    }
  }
  String address() { return "KTX khu B"; }
}
class SmsNotice implements StatusListener {
  public void onStatus(String s) {
    System.out.println("SMS: " + s);
  }
}
class ShopBoard implements StatusListener {
  Shipment shipment;
  ShopBoard(Shipment shipment) { this.shipment = shipment; }
  public void onStatus(String s) {
    String to = shipment.address();
    System.out.println("Bảng: " + s + " tới " + to);
  }
}

class Main {
  public static void main(String[] args) {
    Shipment box = new Shipment();
    SmsNotice sms = new SmsNotice();
    box.subscribe(sms);
    box.subscribe(new ShopBoard(box));
    box.setStatus("đang giao");
    box.unsubscribe(sms);
    box.setStatus("đã giao");
  }
}`,
    read: [
      { at: 'interface StatusListener', say: 'Bản cam kết của người theo dõi: ai muốn nhận tin thì phải có `onStatus`. Có tin mới thì phương thức này được gọi, `s` là trạng thái mới.' },
      { at: 'interface StatusSource {', to: '}', say: 'Bản cam kết của nơi báo tin. `subscribe` là nút Theo dõi, `unsubscribe` là nút Bỏ theo dõi.' },
      { at: 'List<StatusListener> listeners', say: '`List` là danh sách thêm bớt được, `ArrayList` là một loại danh sách có sẵn của Java. Chữ trong `< >` cho biết nó chứa gì. Chạy thật thì thêm `import java.util.*;` ở đầu file.' },
      { at: 'public void subscribe', to: 'listeners.remove(l);', say: 'Theo dõi là thêm vào danh sách (`add`). Bỏ theo dõi là lấy ra khỏi danh sách (`remove`).' },
      { at: 'void setStatus', to: 'l.onStatus(s);', say: 'Phần quan trọng nhất. Ghi trạng thái trước, rồi đi qua từng người trong danh sách và báo cho họ. Ở đây không còn chữ `SmsNotice` hay `ShopBoard` nào.' },
      { at: 'class SmsNotice', to: 'println("SMS: "', say: 'Người theo dõi thứ nhất. Trong code, `SmsNotice` đứng thay cho khách: có tin thì nó nhắn SMS cho khách.' },
      { at: 'class ShopBoard', to: 'println("Bảng: "', say: 'Người theo dõi thứ hai. Bảng cần thêm địa chỉ, nên nó giữ sợi dây nối tới đơn hàng. Có tin thì nó hỏi lại `shipment.address()`.' },
    ],
    run: [
      { at: 'new Shipment()', say: 'Tạo đơn hàng. Chưa ai theo dõi nên danh sách đang trống.', vars: { 'box.listeners': 'trống' } },
      { at: 'SmsNotice sms = new SmsNotice()', to: 'box.subscribe(sms)', say: 'Tạo nơi nhắn SMS rồi cho nó theo dõi đơn hàng.', vars: { 'box.listeners': 'SmsNotice' } },
      { at: 'box.subscribe(new ShopBoard(box))', say: 'Bảng của shop cũng theo dõi. Nó được đưa `box` để lát nữa hỏi địa chỉ.', vars: { 'box.listeners': 'SmsNotice, ShopBoard' } },
      { at: 'status = s;', say: '`box.setStatus("đang giao")` chạy vào đây. Ghi trạng thái trước đã.', vars: { 'box.status': '"đang giao"' } },
      { at: 'l.onStatus(s);', say: 'Vòng lặp, lần 1: `l` là người đầu tiên trong danh sách.', vars: { l: 'SmsNotice' } },
      { at: 'println("SMS: "', say: 'Nó nhắn SMS.', out: 'SMS: đang giao' },
      { at: 'l.onStatus(s);', say: 'Lần 2: vẫn dòng này, nhưng `l` là người khác. Cùng một lời gọi, class khác chạy: đa hình.', vars: { l: 'ShopBoard' } },
      { at: 'String to = shipment.address()', to: 'println("Bảng: "', say: 'Bảng hỏi đơn hàng địa chỉ, rồi ghi cả hai.', vars: { to: '"KTX khu B"' }, out: 'Bảng: đang giao tới KTX khu B' },
      { at: 'box.unsubscribe(sms)', say: 'Khách bấm Bỏ theo dõi. Chương trình vẫn đang chạy, không ai sửa code.', vars: { 'box.listeners': 'ShopBoard', l: null, to: null } },
      { at: 'status = s;', to: 'l.onStatus(s);', say: '`box.setStatus("đã giao")` chạy vào đây. Ghi trạng thái mới, rồi báo. Danh sách chỉ còn một người nên vòng lặp chạy một lần.', vars: { 'box.status': '"đã giao"', l: 'ShopBoard' } },
      { at: 'println("Bảng: "', say: 'Chỉ có bảng được báo, khách không bị nhắn nữa. Kho muốn biết thì viết thêm một class rồi gọi `subscribe`. `Shipment` giữ nguyên.', vars: { to: '"KTX khu B"' }, out: 'Bảng: đã giao tới KTX khu B' },
    ],
  },

  game: {
    plain: 'Bạn nói chuyện xong với bảo vệ ở cổng, thế là xong một bước nhiệm vụ. Thẻ nhiệm vụ đổi chữ, mũi tên chỉ sang chỗ mới. Nơi giữ luật nhiệm vụ chỉ báo tin. Thẻ và mũi tên nghe tin rồi tự đổi.',
    bridge: [
      ['Đơn hàng có tin mới', '`Shipment`', '`QuestTracker`: nơi giữ luật nhiệm vụ. Nó báo tin bằng **signal**, cái chuông báo tin có sẵn của Godot'],
      ['Khách, chủ shop', '`SmsNotice`, `ShopBoard`', '`QuestHud` lo thẻ nhiệm vụ, `GuidanceWiring` lo mũi tên chỉ đường'],
      ['Bấm Theo dõi', '`subscribe(…)`', 'Lệnh `connect`: `QuestHud` và `GuidanceWiring` tự gọi. `GameplayRoot` là nơi ráp các phần của game: nó tạo `QuestTracker` rồi đưa cho họ'],
      ['Bấm Bỏ theo dõi', '`unsubscribe(…)`', 'Lệnh `disconnect`. Mỗi khu vực có bộ mũi tên riêng, bạn sang khu khác thì bộ cũ thôi nghe'],
      ['Báo cho cả danh sách', 'Vòng lặp trong `setStatus(…)`', 'Lệnh `emit`. **Hơi khác**: signal giữ sẵn danh sách và tự gọi từng bên. Game không viết class Subject hay interface Observer riêng, nhưng nơi phát và bên nghe vẫn đủ'],
    ],
    read: {
      advance: [
        { line: 174, has: '_apply_rewards', t: 'Trao phần thưởng của bước vừa xong. Ví dụ ở cổng A là quyền mở bản đồ.' },
        { line: 175, has: 'var step', t: 'Tính số của bước tiếp theo: bước hiện tại cộng 1.' },
        { line: 176, has: 'if step >=', t: 'Đã hết bước chưa? Nếu hết thì nhiệm vụ hoàn thành.' },
        { line: 181, has: 'state.quest_step', t: 'Chưa hết thì ghi lại số bước mới. Giống `status = s` ở ví dụ.' },
        { line: 182, has: 'quest_updated.emit', t: 'Ghi xong mới rung chuông: “nhiệm vụ này vừa sang bước mới”. Ai đã đăng ký thì được gọi.' },
      ],
      root: [
        { line: 72, has: 'QuestTracker.new', t: 'Tạo nơi phát tin. Giống `new Shipment()` ở ví dụ.' },
        { line: 73, has: 'dialogue.line_started', t: 'Từ đây tới dòng 77 là chuyện hội thoại, không phải nhiệm vụ. Đọc lướt qua được.' },
        { line: 82, has: 'quest_updated.connect', t: 'Chính `GameplayRoot` cũng đăng ký nghe. Có tin thì hàm `_on_quest_updated` của nó được gọi.' },
        { line: 83, has: 'start_auto_quests', t: 'Bắt đầu nhiệm vụ. Tin đầu tiên được phát ở đây, nên `QuestHud` phải đăng ký xong từ trước.' },
      ],
      hudShow: [
        { line: 283, has: '_quest = quest', t: 'Nhớ lại nhiệm vụ vừa được gửi kèm theo tin.' },
        { line: 285, has: '_tracker.current_objective', t: 'Hỏi lại nơi phát tin: “bước hiện tại là gì?”. Giống `ShopBoard` hỏi địa chỉ.' },
        { line: 286, has: 'step_text(objective)', t: 'Ghép tên nhiệm vụ và mô tả bước thành chữ trên thẻ. `%` là điền chữ vào chỗ trống.' },
      ],
      release: [
        { line: 58, has: 'func release', t: '`release` nghĩa là “buông ra”. Hàm này được gọi khi người chơi sang khu vực khác.' },
        { line: 59, has: 'disconnect(_on_quest_event)', t: '`disconnect` là bấm Bỏ theo dõi. Ba dòng cho ba tin đã đăng ký.' },
        { line: 62, has: 'is_instance_valid', t: 'Bộ này còn nghe thêm một nơi khác, `_detector`. Nếu nơi đó vẫn còn và mình vẫn đang nghe nó thì cũng ngắt luôn.' },
      ],
    },
    good: 'Xong một bước nhiệm vụ thì nhiều nơi phải đổi theo. `QuestTracker` chỉ phát tin. Thêm một nơi phản ứng mới thì không phải sửa nó.',
    bad: '`QuestTracker` phải gọi thẳng thẻ nhiệm vụ, mũi tên, âm thanh. Thêm một phản ứng là phải sửa luật nhiệm vụ. Máy chủ cũng dùng luật này nhưng không có màn hình, nên lời gọi thẳng sẽ hỏng.',
    weak: 'Nhìn chỗ phát tin không thấy ai sẽ chạy, phải đi tìm từng nơi đã đăng ký. Ai đăng ký muộn thì lỡ những tin đã phát.',
  },

  start: 'Giống như bật thông báo tỉ số của một trận bóng trên điện thoại. Nơi phát tin là…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'obs-v1', text: 'Observer dùng khi một đối tượng [[thay đổi]] thì [[nhiều nơi]] phải được báo. Subject là nơi phát tin, nó giữ [[một danh sách]] bên nhận. Ai cần tin thì [[đăng ký]], hết cần thì hủy. Subject không cần biết họ là ai, nên thêm bên nhận mới [[không phải sửa]] Subject.', extra: ['đúng một nơi', 'kế thừa'] },
    { id: 'obs-v9', text: 'Em dùng Observer vì xong một bước nhiệm vụ thì [[nhiều nơi]] trên màn hình phải đổi theo. Nếu không dùng, QuestTracker phải [[gọi thẳng]] từng nơi, và thêm một nơi là phải [[sửa luật nhiệm vụ]]. Dùng rồi thì QuestTracker chỉ [[báo tin]]. Nơi nào cần thì [[tự đăng ký]].', extra: ['đúng một nơi', 'chấm điểm'] },
    { id: 'obs-v3', text: 'Trong game, Observer nằm ở phần báo tiến độ [[nhiệm vụ]]. Subject là [[QuestTracker]], phát tin bằng [[signal]]. [[QuestHud]] nghe tin để đổi thẻ nhiệm vụ. [[GuidanceWiring]] nghe tin để đổi mũi tên. Muốn nghe thì gọi lệnh [[connect]]. GameplayRoot là nơi tạo QuestTracker và đưa cho họ.', extra: ['ServerScores', 'chấm điểm'] },
    { id: 'obs-v2', text: 'Observer chỉ báo tin, và tin đi [[một chiều]] từ một nơi tới nhiều bên. Nghe xong, mỗi bên [[tự lo]] việc của mình. Mediator thì [[đứng giữa]] nhiều bên. Các bên báo cho nó, rồi nó [[quyết định]] ai làm gì tiếp theo. Hai pattern hay đi chung, vì Mediator thường nghe tin [[bằng Observer]].', extra: ['bằng kế thừa', 'lưu lại'] },
  ],
};
