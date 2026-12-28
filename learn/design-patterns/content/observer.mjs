const S = 'game/scripts/';
const QT = S + 'quest/quest_tracker.gd';
const HUD = S + 'ui/quest_hud.gd';
const GW = S + 'gameplay/guidance_wiring.gd';
const GR = S + 'gameplay/gameplay_root.gd';
const UA = S + 'ui/ui_audio.gd';
const SP = S + 'net/server_progress.gd';
const LL = S + 'gameplay/level_links.gd';

export default {
  id: 'observer',
  name: 'Observer',
  group: 'Behavioral',
  level: 'Đã áp dụng',
  report: '7.2.2',
  where: 'Thông báo tiến độ nhiệm vụ',
  allow: ['attach', 'detach', 'notify', 'getState'],
  one: 'Một đối tượng thay đổi thì mọi đối tượng đã đăng ký được báo tự động, mà nơi phát tin không cần biết ai đang nghe.',
  ask: 'Khi thứ này thay đổi, ai cần biết? Và nó có nên biết tên những người đó không?',

  snippets: {
    signals: { file: QT, start: 6, end: 8, has: 'signal quest_started', title: 'QuestTracker: ba signal nhiệm vụ' },
    advance: { file: QT, start: 173, end: 185, has: 'func _advance', title: 'QuestTracker._advance(): đổi trạng thái rồi phát tin' },
    hudBind: { file: HUD, start: 142, end: 146, has: 'func bind(tracker', title: 'QuestHud.bind(): đăng ký ba signal' },
    hudUpdated: { file: HUD, start: 264, end: 270, has: 'func _on_updated', title: 'QuestHud._on_updated(): phản ứng khi có tin' },
    hudShow: { file: HUD, start: 282, end: 286, has: 'func _show_objective', title: 'QuestHud._show_objective(): hỏi lại Subject' },
    guide: { file: GW, start: 49, end: 51, has: 'quest_started.connect', title: 'GuidanceWiring._init(): đăng ký' },
    release: { file: GW, start: 57, end: 63, has: 'Stops listening', title: 'GuidanceWiring.release(): hủy đăng ký' },
    guideReact: { file: GW, start: 66, end: 78, has: 'func _on_quest_event', title: 'GuidanceWiring: ba hàm nhận tin' },
    root: { file: GR, start: 71, end: 83, has: 'InventorySystem.new', title: 'GameplayRoot._ready(): tạo Subject, nối observer, rồi mới chạy' },
    rootReact: { file: GR, start: 273, end: 280, has: 'func _on_quest_updated', title: 'GameplayRoot._on_quest_updated(): lời thoại tiếp nối' },
    record: { file: GR, start: 301, end: 303, has: 'func _record', title: 'GameplayRoot._record(): đưa sự kiện vào QuestTracker' },
    load: { file: GR, start: 138, end: 147, has: 'func load_progress', title: 'GameplayRoot.load_progress(): nạp tiến độ, gọi thẳng' },
    links: { file: LL, start: 11, end: 22, has: 'func link', title: 'LevelLinks: nhớ mọi kết nối để ngắt một lượt' },
    audio: { file: UA, start: 55, end: 58, has: 'func bind(toast', title: 'UiAudio.bind(): chỉ nghe quest_completed' },
    server: { file: SP, start: 75, end: 89, has: 'func load_player', title: 'ServerProgress: một observer, nhiều Subject' },
    serverRecord: { file: SP, start: 155, end: 171, has: 'func _record', title: 'ServerProgress._record(): lưu theo kết quả trả về' },
  },

  stage1: {
    problem: {
      story: 'Một đơn hàng đổi trạng thái: “đã đóng gói”, “đang giao”, “đã giao”. Mỗi lần đổi phải nhắn SMS cho khách và cập nhật bảng của shop. Class `Shipment` gọi thẳng từng nơi. Tuần sau kho cũng muốn biết, rồi đến app của tài xế. Mỗi người muốn biết là một lần mở lại `Shipment`.',
      pains: [
        '`Shipment` phải biết tên từng class nhận tin. Đáng lẽ việc của nó chỉ là giữ trạng thái đơn hàng.',
        'Kho cũng muốn biết thì phải mở `Shipment` ra sửa. Bớt một bên nhận cũng phải sửa.',
        'Khách không tắt được SMS khi chương trình đang chạy, vì lời gọi đã viết cứng trong code.',
      ],
      before: `class Shipment {
  SmsNotice sms; ShopBoard shop;
  String status;

  void setStatus(String s) {
    status = s;
    sms.send("Đơn hàng: " + s);
    shop.redraw(s);
    // kho cũng muốn biết? lại sửa ở đây
  }
}`,
    },
    idea: [
      'Tìm phần **hay thay đổi**. Ở đây là: ai muốn nhận tin, và có bao nhiêu người.',
      'Mọi bên nhận tin cùng theo một interface tên `StatusListener`. Nó có một phương thức `onStatus()`, được gọi khi có tin.',
      '`Shipment` chỉ giữ một **danh sách** bên nhận. Ai cần tin thì đăng ký, hết cần thì hủy.',
      'Trạng thái đổi xong, `Shipment` đi qua danh sách và gọi từng bên. Mỗi bên tự biết phải làm gì.',
    ],
    analogy: {
      text: 'Kênh YouTube: bạn bấm đăng ký một lần, từ đó có video mới là nhận thông báo. Chủ kênh không gọi cho từng người và cũng không biết bạn xem ngay hay để sau. Hủy đăng ký thì thôi nhận.',
      map: [['Kênh YouTube', 'Subject'], ['Người đăng ký', 'Observer'], ['Nút Đăng ký / Hủy đăng ký', '`subscribe()` / `unsubscribe()`, sách GoF gọi là `attach()` / `detach()`'], ['Thông báo có video mới', 'Vòng lặp gọi `onStatus()`, sách GoF gọi là `notify()` gọi `update()`']],
    },
    after: `interface StatusListener { void onStatus(String status); }

interface StatusSource {                       // Subject
  void subscribe(StatusListener l);
  void unsubscribe(StatusListener l);
}
class Shipment implements StatusSource {       // ConcreteSubject
  private final List<StatusListener> listeners = new ArrayList<>();
  private String status;
  public void subscribe(StatusListener l) { listeners.add(l); }
  public void unsubscribe(StatusListener l) { listeners.remove(l); }

  void setStatus(String s) {
    status = s;                                // đổi xong rồi mới báo
    for (StatusListener l : List.copyOf(listeners)) l.onStatus(s);
  }
  String address() { return "KTX khu B"; }
}
class SmsNotice implements StatusListener {    // dùng tin gửi kèm: push
  public void onStatus(String s) { System.out.println("SMS: " + s); }
}
class ShopBoard implements StatusListener {    // hỏi thêm Subject: pull
  private final Shipment shipment;
  ShopBoard(Shipment s) { shipment = s; }
  public void onStatus(String s) {
    System.out.println(s + " tới " + shipment.address());
  }
}`,
    afterNote: 'Kho muốn biết thì viết thêm class `WarehouseNotice`, rồi gọi `subscribe()` cho nó. `Shipment` không đổi một dòng.',
    uml: {
      nodes: [
        { id: 'sub', kind: 'interface', role: 'Subject', name: 'StatusSource', members: ['+ subscribe(l)', '+ unsubscribe(l)'], x: 0, y: 0, tip: 'Bản cam kết của nơi phát tin: phải cho người khác đăng ký và hủy đăng ký. Sách gốc về pattern (gọi tắt là GoF) đặt tên hai việc này là attach() và detach().' },
        { id: 'ob', kind: 'interface', role: 'Observer', name: 'StatusListener', members: ['+ onStatus(status)'], x: 2, y: 0, tip: 'Kiểu chung của mọi bên nhận tin. Nơi phát tin chỉ biết họ có onStatus(), không biết gì thêm. GoF gọi phương thức này là update().' },
        { id: 'con', kind: 'class', role: 'ConcreteSubject', name: 'Shipment', members: ['- listeners', '- status', '+ setStatus(s)', '+ address()'], x: 0, y: 1, tip: 'Nơi có tin thật. Nó giữ trạng thái và danh sách bên nhận. Vòng lặp trong setStatus() là việc báo tin, GoF gọi là notify().' },
        { id: 'b', kind: 'class', role: 'ConcreteObserver', name: 'ShopBoard', members: ['- shipment', '+ onStatus(status)'], x: 2, y: 1, tip: 'Một bên nhận cụ thể. Có tin thì nó hỏi thêm địa chỉ, nên phải giữ một Shipment. Cách hỏi lại này gọi là pull (kéo).' },
        { id: 'a', kind: 'class', role: 'ConcreteObserver', name: 'SmsNotice', members: ['+ onStatus(status)'], x: 3, y: 1, tip: 'Một bên nhận cụ thể khác. Nó dùng luôn trạng thái được gửi kèm, không cần biết Shipment. Cách gửi kèm này gọi là push (đẩy).' },
      ],
      edges: [
        { from: 'con', to: 'sub', kind: 'realize', label: '', tip: 'Shipment implements StatusSource: đã cam kết cho đăng ký và hủy.' },
        { from: 'con', to: 'ob', kind: 'aggregate', label: '0..*', tip: 'Shipment giữ một danh sách StatusListener. Ký hiệu 0..* nghĩa là có thể không có ai, một hoặc nhiều. Sách vẽ mũi tên này xuất phát từ Subject.' },
        { from: 'b', to: 'ob', kind: 'realize', label: '', tip: 'ShopBoard implements StatusListener, nên vào được danh sách.' },
        { from: 'a', to: 'ob', kind: 'realize', label: '', tip: 'SmsNotice cũng vậy. Thêm một bên nhận mới là thêm một ô như thế này.' },
        { from: 'b', to: 'con', kind: 'assoc', label: 'pull', tip: 'ShopBoard biết Shipment để hỏi địa chỉ. Chiều ngược lại thì không: Shipment không biết có class ShopBoard.' },
      ],
    },
    seq: {
      title: 'Đăng ký, đổi trạng thái, hủy đăng ký',
      actors: [{ id: 'cl', name: 'Client' }, { id: 's', name: 'Shipment' }, { id: 'a', name: 'SmsNotice' }, { id: 'b', name: 'ShopBoard' }],
      steps: [
        { from: 'cl', to: 's', msg: 'subscribe(sms), subscribe(board)', text: '“Client” là đoạn code đứng ngoài, ở đây là `main`, không phải khách hàng. Nó cho hai bên đăng ký vào danh sách. Shipment chỉ thấy hai StatusListener, không biết đó là class nào.' },
        { from: 'cl', to: 's', msg: 'setStatus("đang giao")', text: 'Đơn hàng đổi trạng thái. Nó ghi trạng thái trước, rồi mới bắt đầu báo.' },
        { from: 's', to: 'a', msg: 'onStatus("đang giao")', text: 'Trạng thái mới được gửi kèm theo tin, SMS dùng ngay. Cách này gọi là push (đẩy).' },
        { from: 's', to: 'b', msg: 'onStatus("đang giao")', text: 'Vẫn lời gọi đó, nhưng lần này class ShopBoard chạy. Shipment không phân biệt hai bên.' },
        { from: 'b', to: 's', msg: 'address()', text: 'Bảng của shop cần thêm địa chỉ nên hỏi lại đơn hàng. Cách này gọi là pull (kéo).' },
        { from: 'cl', to: 's', msg: 'unsubscribe(sms)', text: 'Khách tắt SMS. SmsNotice ra khỏi danh sách, chương trình vẫn đang chạy.' },
        { from: 'cl', to: 's', msg: 'setStatus("đã giao")', text: 'Đơn hàng lại đổi trạng thái. Lần này danh sách chỉ còn ShopBoard.' },
      ],
    },
    principles: [
      ['Loose coupling', 'Subject chỉ biết bên nhận có `onStatus()`, không biết đó là class nào.'],
      ['Open/Closed', 'Thêm bên nhận bằng class mới và một lần đăng ký, không sửa Subject.'],
      ['Single Responsibility', 'Subject giữ trạng thái; hiển thị, âm thanh, gửi tin là việc của từng Observer.'],
      ['Program to an interface', 'Danh sách chứa kiểu chung, không chứa class cụ thể.'],
    ],
    pros: ['Một nơi đổi, nhiều nơi được báo.', 'Thêm hoặc bớt bên nhận ngay khi chương trình đang chạy.', 'Không có ai đăng ký thì nơi phát tin vẫn chạy được, nên dễ dùng lại và dễ kiểm thử.'],
    cons: ['Đọc chỗ phát tin không thấy ai sẽ chạy, nên khó lần theo code.', 'Quên hủy đăng ký thì bên nhận cũ vẫn bị gọi. Nó cũng có thể nằm mãi trong bộ nhớ.', 'Đừng viết code dựa vào việc ai được báo trước, ai được báo sau.'],
    avoid: 'Khi chỉ có một bên nhận cố định. Hoặc khi các bước phải chạy đúng thứ tự và cùng thành công. Lúc đó gọi thẳng rõ ràng hơn.',
    recall: [
      ['Vì sao thêm một người nhận tin mà không phải sửa nơi phát tin?', 'Vì nơi phát tin chỉ giữ một danh sách và báo cho cả danh sách. Người mới tự đăng ký để vào danh sách đó.'],
      ['Nghe tin xong thì ai quyết định việc tiếp theo: trong Observer, và trong Mediator?', 'Trong Observer, mỗi bên nghe tự lo việc của mình. Trong Mediator, người đứng giữa quyết định ai làm gì tiếp theo.'],
    ],
    feynman: {
      q: 'Giải thích Observer cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng đơn hàng, YouTube hay đặt báo). Nói rõ: ai phát tin, ai nhận tin, làm sao để bắt đầu và thôi nhận.',
      points: [
        { id: 'src', label: 'Có một nơi phát tin khi có thay đổi', w: 3, any: ['phát tin', 'thông báo', 'gửi tin', 'báo tin', 'được báo', 'báo cho', 'nhắn cho', 'đăng tin', 'phát ra'], hint: 'Chuyện gì xảy ra ở nguồn, và nguồn làm gì sau đó?' },
        { id: 'reg', label: 'Bên nhận tự đăng ký và hủy được', w: 4, any: ['đăng ký', 'theo dõi', 'tham gia', 'vào nhóm', 'rời nhóm', 'hủy', 'subscribe', 'ghi tên', 'bật thông báo', 'tắt thông báo'], hint: 'Làm sao một người bắt đầu nhận, rồi thôi không nhận nữa?' },
        { id: 'loose', label: 'Nơi phát không cần biết từng người hay họ làm gì', w: 3, any: ['không cần biết', 'không biết ai', 'không quan tâm', 'không phải gọi từng', 'không cần gọi từng', 'mỗi người tự', 'ai làm gì thì làm', 'tự quyết định', 'tự xử lý', 'không phải nhắn từng', 'không cần sửa'], hint: 'Có thêm mười người nhận thì nơi phát có phải đổi gì không?' },
      ],
      model: 'Nhóm Zalo của lớp: ai muốn biết lịch học thì tham gia nhóm. Lịch đổi, lớp trưởng gửi tin một lần, mọi người trong nhóm đều nhận được. Lớp trưởng không cần biết từng người sẽ làm gì: người đặt báo thức, người đổi ca làm. Ai không học nữa thì rời nhóm và thôi nhận tin.',
    },
    cite: [
      { hf: 51, key: 'one-to-many dependency', note: 'định nghĩa Observer' },
      { hf: 52, key: 'registerObserver', note: 'sơ đồ lớp bốn vai trò' },
      { hf: 53, key: 'loosely coupled designs', note: 'nguyên tắc loose coupling' },
      { hf: 63, key: 'public getter methods', note: 'tranh luận push và pull' },
      { hf: 70, key: 'Never depend on order', note: 'không dựa vào thứ tự thông báo' },
      { hf: 622, key: 'centralize complex communications', note: 'so với Mediator' },
    ],
  },

  stage2: {
    image: { file: 'quest-after.webp', alt: 'Sau khi trình giấy báo ở cổng A: thẻ nhiệm vụ đổi thành Vào tòa A nhận thẻ sinh viên, có mũi tên chỉ đường và thông báo Đã có bản đồ', cap: 'Xong một bước nhiệm vụ: thẻ đổi chữ, mũi tên đổi hướng, thông báo mở bản đồ. Tất cả bắt đầu từ một lần báo tin của `QuestTracker`.' },
    feature: 'Người chơi nói chuyện với bảo vệ ở cổng A là xong bước đầu của nhiệm vụ “Trở thành Uiter”. Ngay lúc đó thẻ nhiệm vụ đổi nội dung, mũi tên chỉ sang tòa A, bản đồ được mở. Khi xong cả nhiệm vụ còn có âm thanh và màn chào mừng.',
    why: '`QuestTracker` chỉ giữ luật nhiệm vụ. Một thay đổi của nó kéo theo **nhiều** phản ứng thuộc nhiều phần khác nhau, và danh sách đó còn dài thêm. Đúng quan hệ một–nhiều, nên `QuestTracker` phát **signal**. Signal là cơ chế báo tin có sẵn của Godot: bên nghe gọi `connect` để đăng ký, `disconnect` để hủy, còn nơi phát gọi `emit` để báo.',
    roles: [
      { role: 'Subject', cls: 'QuestTracker', file: QT, duty: 'Giữ luật nhiệm vụ. Phát ba tin: `quest_started` (bắt đầu), `quest_updated` (có tiến triển), `quest_completed` (xong hết).' },
      { role: 'Observer', cls: 'QuestHud', file: HUD, duty: 'Nghe cả ba tin để đổi chữ trên thẻ nhiệm vụ.' },
      { role: 'Observer', cls: 'GuidanceWiring', file: GW, duty: 'Nghe cả ba tin. Chỉ lại mũi tên và dấu trên bản đồ, mở khóa bản đồ.' },
      { role: 'Observer (kiêm nơi nối dây)', cls: 'GameplayRoot', file: GR, duty: 'Tạo `QuestTracker` rồi đưa nó cho bên nhận, ví dụ qua hàm `bind()` của `QuestHud`. Trong hàm đó, `QuestHud` tự đăng ký nghe tin. Bản thân `GameplayRoot` cũng nghe `quest_updated` để nhân vật nói tiếp.' },
      { role: 'Observer', cls: 'UiAudio', file: UA, duty: 'Chỉ nghe `quest_completed`. Có tin thì phát âm thanh `quest_done`.' },
      { role: 'Observer (server)', cls: 'ServerProgress', file: SP, duty: 'Chạy trên máy chủ. Nghe `quest_completed` của từng người chơi, rồi báo tiếp bằng signal `quest_finished`.' },
    ],
    uml: {
      nodes: [
        { id: 'qt', kind: 'class', role: 'Subject', name: 'QuestTracker', file: QT, members: ['+ quest_started', '+ quest_updated', '+ quest_completed', '+ record_event()', '- _advance()'], x: 1, y: 1, tip: 'Nơi phát tin. File này không nhắc tới thẻ nhiệm vụ, mũi tên hay âm thanh. Danh sách bên nhận do signal của Godot giữ.' },
        { id: 'hud', kind: 'class', role: 'Observer', name: 'QuestHud', file: HUD, members: ['- _tracker', '+ bind()', '- _on_updated()'], x: 0, y: 0, tip: 'Thẻ nhiệm vụ trên màn hình. Nó nghe ba signal và giữ _tracker để hỏi lại bước hiện tại.' },
        { id: 'gw', kind: 'class', role: 'Observer', name: 'GuidanceWiring', file: GW, members: ['- _tracker', '+ refresh()', '+ release()'], x: 1, y: 0, tip: 'Lo phần chỉ đường. Mỗi level (khu vực chơi) có một bộ riêng, nên cần release() để hủy đăng ký khi rời đi.' },
        { id: 'ua', kind: 'class', role: 'Observer', name: 'UiAudio', file: UA, members: ['+ bind()', '+ play()'], x: 2, y: 0, tip: 'Lo phần âm thanh. Nó đăng ký nghe quest_completed bằng một lambda (hàm không tên), rồi không giữ QuestTracker nữa.' },
        { id: 'gr', kind: 'class', role: 'Observer, nơi nối dây', name: 'GameplayRoot', file: GR, members: ['+ quest_tracker', '- _record()', '- _on_quest_updated()'], x: 0, y: 2, tip: 'Tạo QuestTracker và đưa nó cho các bên nhận. Bản thân nó cũng nghe quest_updated.' },
        { id: 'sp', kind: 'class', role: 'Observer (server)', name: 'ServerProgress', file: SP, members: ['- _players', '- _on_quest_completed()'], x: 2, y: 2, tip: 'Trên máy chủ, mỗi người chơi có một QuestTracker riêng. Khi đăng ký, nó gắn kèm mã của người chơi, nên có tin là biết của ai.' },
        { id: 'st', kind: 'data', role: 'Trạng thái', name: 'GameState', file: QT, members: ['+ quest_status', '+ quest_step'], x: 3, y: 1, tip: 'Nơi ghi nhiệm vụ đang ở bước nào. QuestTracker ghi vào đây trước, rồi mới phát tin.' },
      ],
      edges: [
        { from: 'hud', to: 'qt', kind: 'assoc', label: 'connect', tip: 'QuestHud biết QuestTracker. QuestTracker không biết QuestHud. Vì vậy mũi tên chỉ có một chiều.' },
        { from: 'gw', to: 'qt', kind: 'assoc', label: 'connect', tip: 'Đăng ký bằng connect() trong _init(). Hủy bằng disconnect() trong release().' },
        { from: 'ua', to: 'qt', kind: 'depend', label: 'connect', tip: 'Nét đứt vì UiAudio chỉ dùng QuestTracker một lần, qua tham số của bind().' },
        { from: 'gr', to: 'qt', kind: 'compose', label: 'tạo', tip: 'Hình thoi đặc: GameplayRoot tự tạo QuestTracker trong _ready(), rồi đăng ký nghe quest_updated.' },
        { from: 'sp', to: 'qt', kind: 'compose', label: 'mỗi người 1', tip: 'Mỗi khi có người đăng nhập, load_player() tạo một QuestTracker cho họ và đăng ký nghe quest_completed.' },
        { from: 'qt', to: 'st', kind: 'assoc', label: 'state', tip: 'QuestTracker đọc và ghi trạng thái ở GameState.' },
      ],
    },
    seq: {
      title: 'Nói chuyện xong với bảo vệ ở cổng A',
      actors: [{ id: 'r', name: 'GameplayRoot' }, { id: 't', name: 'QuestTracker' }, { id: 'h', name: 'QuestHud' }, { id: 'g', name: 'GuidanceWiring' }],
      steps: [
        { from: 'r', to: 'h', msg: 'bind(quest_tracker)', text: 'Lúc khởi động, GameplayRoot đưa QuestTracker cho QuestHud. QuestHud tự đăng ký nghe ba signal. Nơi tạo và nối các object như GameplayRoot gọi là composition root.', code: { s: 'hudBind', a: 142, b: 146 } },
        { from: 'r', to: 't', msg: 'record_event(TALKED_TO, id)', text: 'Hội thoại đóng lại. GameplayRoot báo cho QuestTracker: người chơi đã nói chuyện với bảo vệ.', code: { s: 'record', a: 301, b: 303 } },
        { from: 't', to: 't', msg: '_advance(quest)', text: 'Trao phần thưởng của bước vừa xong: đánh dấu là đã được mở bản đồ. Rồi tăng số bước. Lúc này chưa phát tin nhiệm vụ nào.', code: { s: 'advance', a: 174, b: 181 } },
        { from: 't', to: 'h', msg: 'quest_updated(quest, 1)', text: 'Giờ mới phát tin. emit gọi ngay từng hàm đã đăng ký, lần lượt. QuestHud đăng ký trước nên được gọi trước.', code: { s: 'hudUpdated', a: 264, b: 267 } },
        { from: 'h', to: 't', msg: 'current_objective(quest)', text: 'Tin có gửi kèm số bước, nhưng QuestHud không dùng. Nó hỏi lại QuestTracker để lấy mô tả bước mới. Đây là pull.', code: { s: 'hudShow', a: 285, b: 286 } },
        { from: 't', to: 'r', msg: 'quest_updated(quest, 1)', text: 'GameplayRoot cũng nghe tin này. Nó xem bước vừa xong có câu thoại nào nói tiếp không. Bước ở cổng A thì không có.', code: { s: 'rootReact', a: 273, b: 280 } },
        { from: 't', to: 'g', msg: 'quest_updated(quest, 1)', text: 'GuidanceWiring gọi refresh(). Mũi tên chỉ sang tòa A và bản đồ được mở khóa.', code: { s: 'guideReact', a: 70, b: 71 } },
        { from: 't', to: 'r', msg: 'true', ret: true, text: 'Mọi bên nghe chạy xong thì record_event() mới trả về. GameplayRoot phát signal quest_event để báo cho máy chủ.', code: { s: 'record', a: 302, b: 303 } },
      ],
    },
    walk: [
      { s: 'advance', text: 'Phần quan trọng nhất của Subject. Nó ghi trạng thái xong rồi mới `emit`. Ở đây không có tên class giao diện nào.', notes: [
        { line: 179, has: 'quest_completed.emit', t: 'Xong bước cuối thì chỉ phát `quest_completed`, không phát `quest_updated`.' },
        { line: 184, has: 'is_satisfied', t: 'Chỉ dành cho bước chụp ảnh. Đã chụp đủ từ trước thì đi tiếp luôn. Khi đó một việc có thể gây ra nhiều lần phát tin.' } ] },
      { s: 'root', text: 'Nơi tạo Subject và đưa nó cho bên nhận, gọi là composition root. Đăng ký xong mới gọi `start_auto_quests()`. Gọi sớm hơn thì `QuestHud` lỡ mất tin đầu tiên.', notes: [
        { line: 78, has: 'quest_hud.bind', t: 'Đưa `QuestTracker` cho `QuestHud`. Lệnh `connect` nằm bên trong hàm `bind()` này.' } ] },
      { s: 'hudShow', text: 'Tin gửi tới đã kèm `quest`, đó là push. Phần còn thiếu thì `QuestHud` hỏi lại `_tracker`, đó là pull. Game dùng cả hai.', notes: [] },
      { s: 'release', text: 'Level là một khu vực chơi, như sân trường hay tòa A. `QuestTracker` tồn tại lâu hơn level. Đổi level thì bộ chỉ đường cũ phải hủy đăng ký, rồi mới tạo bộ mới.', notes: [] },
    ],
    benefits: [
      'Thêm phản ứng mới không phải sửa `QuestTracker`. `WelcomeWiring` và `GateOpening` cũng nối vào theo cách này.',
      'Server dùng lại nguyên `QuestTracker` dù không có giao diện nào.',
      'Kiểm thử luật nhiệm vụ chỉ cần nối một hàm ghi lại signal, không cần dựng màn hình.',
    ],
    without: 'Không có Observer, `_advance()` phải gọi thẳng thẻ nhiệm vụ, mũi tên, lời thoại, âm thanh, màn chào mừng và cảnh mở cổng. Class luật nhiệm vụ phụ thuộc sáu class phía client, nên server không dùng lại được. Mỗi lần đổi level còn phải gán lại tham chiếu tới bộ chỉ đường mới.',
    withoutCode: `# Phác họa, KHÔNG có trong game
func _advance(quest):
	state.quest_step[quest.quest_id] += 1
	quest_hud.show_step(quest)
	guidance.refresh()
	gameplay.say_follow_up(quest)
	if finished:
		ui_audio.play("quest_done")
		welcome.show()
	# server chạy file này thì quest_hud là gì?`,
    limits: [
      'Đọc `quest_updated.emit()` không thấy ai sẽ chạy, phải tìm mọi chỗ `connect`.',
      'Nạp tiến độ từ server ghi thẳng vào `GameState`, hầu như không phát signal nhiệm vụ. Vì vậy `load_progress()` phải tự gọi `show_current()` và `refresh()`.',
      'Signal không phát lại cho người đến sau. `GuidanceWiring` tạo sau khi nhiệm vụ đã bắt đầu nên `bind_level()` gọi `refresh()` một lần.',
      'Ghép lỏng một chiều: `QuestHud` vẫn biết rõ class `QuestTracker`.',
    ],
    drift: [
      { t: 'Báo cáo trích `_advance()` ở dòng 169–178; nay là 173–182. Đoạn trích bỏ ba dòng cuối: bước chụp ảnh đã đủ ảnh thì hàm gọi lại chính nó. Vì vậy “chỉ một trong hai signal” đúng cho **mỗi lần gọi** `_advance()`. Nhiệm vụ hiện có không có bước chụp ảnh nên chưa gặp.', s: 'advance' },
      { t: 'Bảng 7.3 ghi `ServerProgress` nhận signal để “ghi nhận nhiệm vụ đã xong”. Trong code, hàm nhận signal chỉ phát tiếp `quest_finished`, để phòng chat báo tin khi người chơi xong nhiệm vụ đầu tiên. Việc lưu tiến độ nằm ở `_record()`, dựa vào giá trị trả về của `record_event()`. Điểm này đã vậy ở commit của báo cáo.', s: 'serverRecord' },
      { t: 'Báo cáo nói quên ngắt kết nối thì hàm có thể bị gọi lặp. Đúng khi observer cũ còn sống. Thử trên Godot 4.7.2: observer `RefCounted` không còn ai giữ thì bị hủy và kết nối tự mất. `release()` làm việc này chắc chắn, không phụ thuộc ai còn giữ tham chiếu.', s: 'release' },
    ],
    recall: [
      ['Người chơi vừa xong một bước nhiệm vụ. Ai phát tin, ai nghe tin và họ làm gì?', '`QuestTracker` phát tin. `QuestHud` nghe rồi đổi thẻ nhiệm vụ. `GuidanceWiring` nghe rồi chỉ mũi tên sang chỗ mới.'],
      ['Nếu không dùng Observer thì `QuestTracker` gặp rắc rối gì?', 'Nó phải gọi thẳng từng nơi: thẻ nhiệm vụ, mũi tên, âm thanh. Thêm một phản ứng là phải sửa luật nhiệm vụ.'],
    ],
    cite: [{ rp: '7.2.2', note: 'Observer trong đồ án' }, { s: 'signals' }, { s: 'advance' }, { s: 'hudBind' }, { s: 'release' }],
  },

  quiz: [
    { id: 'obs-q1', stage: 1, level: 1, core: true, q: 'Tình huống nào hợp với Observer nhất?', options: [
      { t: 'Một phép tính có nhiều công thức, người dùng chọn một công thức để chạy', why: 'Nhiều cách làm cho một việc là Strategy.' },
      { t: 'Một đối tượng đổi trạng thái, nhiều nơi phải cập nhật theo và số nơi đó hay thay đổi', ok: true, why: 'Đúng: quan hệ một–nhiều, và tập bên nhận không cố định.' },
      { t: 'Nhiều đối tượng gọi chéo nhau, cần một nơi giữ luật ai làm gì tiếp theo', why: 'Cần nơi điều phối tập trung là Mediator.' },
      { t: 'Một thao tác cần được lưu lại để có thể xếp hàng hoặc hoàn tác về sau', why: 'Gói yêu cầu thành đối tượng là Command.' } ] },
    { id: 'obs-q2', stage: 1, level: 1, core: true, q: 'Trong Observer, nơi phát tin (Subject) biết gì về những bên nghe tin?', options: [
      { t: 'Chỉ biết họ có chung một cách nhận tin, không cần biết họ là ai', ok: true, why: 'Đúng: đó là loose coupling, nghĩa là hai bên ít biết về nhau. Vì vậy thêm bên nghe mới không phải sửa nơi phát tin.' },
      { t: 'Biết rõ tên từng bên và việc từng bên sẽ làm', why: 'Đó là cách cũ: mỗi bên nghe là một dòng gọi viết sẵn. Observer muốn bỏ điều này.' },
      { t: 'Không biết gì, cứ vài phút các bên nghe lại tới hỏi một lần', why: 'Hỏi theo chu kỳ gọi là polling. Trong Observer, nơi có tin chủ động báo.' },
      { t: 'Biết ai quan trọng hơn để báo cho người đó trước', why: 'Observer không hứa ai được báo trước, nên đừng viết code dựa vào thứ tự.' } ] },
    { id: 'obs-q3', stage: 1, level: 2, core: true, q: 'Phân biệt Observer với Mediator, câu nào đúng nhất?', options: [
      { t: 'Observer dùng cho giao diện, còn Mediator dùng cho phần xử lý', why: 'Cả hai dùng được ở cả hai phần. Chúng khác nhau ở mục đích.' },
      { t: 'Observer cho đăng ký lúc chạy, còn Mediator phải cố định lúc biên dịch', why: 'Mediator cũng nhận thành viên lúc chạy được.' },
      { t: 'Hai pattern loại trừ nhau, một class không thể tham gia cả hai', why: 'Thường đi cùng nhau: Mediator nghe các thành viên bằng Observer.' },
      { t: 'Observer truyền tin một chiều; Mediator giữ luật phối hợp giữa nhiều bên', ok: true, why: 'Đúng: hãy hỏi “có nơi nào quyết định bước tiếp theo không?”.' } ] },
    { id: 'obs-q11', stage: 2, level: 1, core: true, q: 'Vì sao phần báo tiến độ nhiệm vụ hợp với Observer?', options: [
      { t: 'Vì xong một bước thì nhiều nơi trên màn hình phải đổi theo', ok: true, why: 'Đúng: một nơi thay đổi, nhiều nơi cần biết, và có thể còn thêm nơi mới.' },
      { t: 'Vì mỗi nhiệm vụ có một công thức tính điểm khác nhau', why: 'Nhiều cách làm cho cùng một việc là dấu hiệu của Strategy.' },
      { t: 'Vì người chơi cần quay lại bước nhiệm vụ trước đó', why: 'Lưu lại để quay về như cũ là việc của Memento.' },
      { t: 'Vì cần một nơi ra lệnh cho thẻ nhiệm vụ và mũi tên', why: 'Nơi đứng giữa ra lệnh là Mediator. `QuestTracker` chỉ báo tin, thẻ và mũi tên tự đổi.' } ] },
    { id: 'obs-q5', stage: 2, level: 1, core: true, q: 'Trong tính năng nhiệm vụ của game, class nào là Subject, tức là nơi phát tin?', options: [
      { t: '`GameplayRoot`, vì nó tạo ra `QuestTracker` và đưa cho các bên', why: 'Nó là nơi ráp các phần của game. Tin “xong một bước” do `QuestTracker` phát, còn `GameplayRoot` cũng chỉ là một bên nghe tin đó.' },
      { t: '`QuestHud`, vì nó hiện tiến độ nhiệm vụ cho người chơi', why: 'Đây là Observer: nhận tin rồi vẽ lại thẻ.' },
      { t: '`QuestTracker`, vì nó giữ luật nhiệm vụ và báo tin khi có tiến triển', ok: true, why: 'Đúng: thay đổi xảy ra ở đây, và lệnh báo tin `emit` cũng gọi ở đây.' },
      { t: '`GameState`, vì số bước nhiệm vụ được lưu ở đó', why: 'Nó giữ dữ liệu, nhưng các signal nhiệm vụ do `QuestTracker` phát.' } ] },
    { id: 'obs-q6', stage: 2, level: 2, s: 'advance', q: 'Người chơi vừa xong bước cuối cùng của nhiệm vụ. Chuyện gì xảy ra trong lần gọi `_advance()` này?', options: [
      { t: 'Phát `quest_updated` rồi phát tiếp `quest_completed`', why: 'Hai lệnh nằm ở hai nhánh `if/else`, một lần gọi chỉ vào một nhánh.' },
      { t: 'Chỉ phát `quest_completed`, sau khi trạng thái đã là COMPLETED', ok: true, why: 'Đúng: ai muốn phản ứng với mọi bước, kể cả bước cuối, phải nghe cả hai signal.' },
      { t: 'Chỉ phát `quest_updated`, còn HUD tự biết nhiệm vụ đã hết', why: 'Bước cuối vào nhánh `step >= size()`, ở đó chỉ có `quest_completed`.' },
      { t: 'Phát `quest_completed` trước, sau đó mới ghi trạng thái', why: 'Ghi trạng thái trước. Nếu ngược lại, observer hỏi lại sẽ đọc dữ liệu cũ.' } ] },
    { id: 'obs-q7', stage: 2, level: 2, s: 'hudBind', q: 'Đối chiếu với UML của GoF, ba lệnh `connect` này ứng với gì?', options: [
      { t: '`attach()`: đưa Observer vào danh sách của Subject', ok: true, why: 'Đúng: signal giữ danh sách, `connect` thêm vào, `disconnect` bớt ra, `emit` là thông báo.' },
      { t: '`notify()`: báo cho mọi Observer rằng có thay đổi', why: 'Việc đó là `emit()`, nằm trong `QuestTracker`.' },
      { t: '`update()`: phần xử lý khi Observer nhận được tin', why: 'Phần xử lý là các hàm `_on_started`, `_on_updated`, `_on_completed`.' },
      { t: '`getState()`: Observer lấy dữ liệu từ Subject', why: 'Lấy dữ liệu là lời gọi `current_objective()` trong `_show_objective()`.' } ] },
    { id: 'obs-q8', stage: 2, level: 2, s: 'root', q: 'Nếu chuyển dòng `start_auto_quests()` lên ngay sau dòng tạo `QuestTracker` thì sao?', options: [
      { t: 'Không khác gì, vì signal được giữ lại cho observer nối sau', why: 'Signal không được lưu. Ai nối sau thì lỡ tin.' },
      { t: 'Godot báo lỗi vì phát một signal chưa có ai nối vào', why: 'Phát signal không ai nghe là hợp lệ, không báo lỗi.' },
      { t: 'Nhiệm vụ không bắt đầu, vì cần ít nhất một observer', why: 'Trạng thái vẫn đổi. Subject không phụ thuộc việc có observer hay không.' },
      { t: 'Nhiệm vụ vẫn bắt đầu nhưng `QuestHud` lỡ mất `quest_started`', ok: true, why: 'Đúng: `emit` gọi những ai đang nối tại thời điểm đó, nên phải nối dây trước.' } ] },
    { id: 'obs-q9', stage: 2, level: 3, s: 'release', q: 'Vì sao `GuidanceWiring` có `release()`, còn `QuestHud` thì không?', options: [
      { t: 'Vì `QuestHud` chỉ đọc dữ liệu nên không cần hủy đăng ký', why: 'Đọc hay ghi không liên quan; vấn đề là vòng đời của hai bên.' },
      { t: 'Vì `GuidanceWiring` nghe nhiều signal của `QuestTracker` hơn', why: 'Cả hai đều nghe đủ ba signal.' },
      { t: 'Vì `GuidanceWiring` được tạo mới theo level, còn `QuestTracker` sống qua mọi level', ok: true, why: 'Đúng: observer sống ngắn hơn Subject nên cần ngắt rõ ràng lúc đổi level. Godot tự bỏ kết nối khi observer bị hủy, nhưng `release()` bảo đảm bộ cũ thôi nghe ngay, dù còn ai giữ nó hay không. `QuestHud` nằm trong phần khung, sống cùng `QuestTracker`.' },
      { t: 'Vì Godot không cho hai đối tượng cùng nối vào một signal', why: 'Một signal nối được nhiều đối tượng, đó chính là quan hệ một–nhiều.' } ] },
    { id: 'obs-q10', stage: 2, level: 3, s: 'serverRecord', q: 'Server lưu tiến độ khi `changed` là true, chứ không lưu trong hàm nhận signal. Lý do hợp lý nhất?', options: [
      { t: 'Vì server không dùng được signal của Godot', why: 'Dùng được: chính hàm này nối `item_added`, và `load_player()` nối `quest_completed`.' },
      { t: 'Vì lưu là bước bắt buộc, cần chạy đúng một lần sau khi mọi thay đổi đã xong', ok: true, why: 'Đúng: lưu, đổi trang phục, gửi về client phải theo thứ tự. Gọi thẳng rõ hơn phát tin.' },
      { t: 'Vì `QuestTracker` trên server không phát signal nào', why: 'Vẫn là class đó, vẫn phát. `_on_quest_completed()` của server đang nghe.' },
      { t: 'Vì signal chạy bất đồng bộ nên có thể lưu trễ', why: '`emit` chạy đồng bộ: gọi xong mọi hàm rồi mới đi tiếp.' } ] },
  ],

  cards: [
    { id: 'obs-c1', stage: 1, f: 'Observer giải quyết bài toán gì?', b: 'Một thứ thay đổi thì nhiều nơi khác cần biết. Observer giúp báo cho tất cả, mà nơi phát tin không cần biết họ là ai.' },
    { id: 'obs-c9', stage: 1, f: 'Vì sao thêm một bên nghe mà không phải sửa nơi phát tin?', b: 'Vì nơi phát tin chỉ giữ một danh sách và báo cho cả danh sách. Bên nghe mới tự đăng ký vào đó.' },
    { id: 'obs-c3', stage: 1, f: 'Observer hay Mediator: câu hỏi phân biệt nhanh?', b: 'Có nơi nào quyết định “ai làm gì tiếp theo” không? Có là Mediator. Chỉ báo tin một chiều là Observer.' },
    { id: 'obs-c4', stage: 1, f: 'Dùng Observer thì mất gì? Kể hai điều.', b: 'Nhìn chỗ phát tin không thấy ai sẽ chạy, nên khó lần theo code. Quên hủy đăng ký thì bên nghe cũ vẫn bị gọi.' },
    { id: 'obs-c5', stage: 2, f: 'Observer nằm ở đâu trong game?', b: 'Phần báo tiến độ nhiệm vụ. Nơi phát tin (Subject) là `QuestTracker`. Hai bên nghe cần nhớ: `QuestHud` đổi thẻ nhiệm vụ, `GuidanceWiring` đổi mũi tên.' },
    { id: 'obs-c10', stage: 2, f: 'Vì sao phần nhiệm vụ dùng Observer?', b: 'Xong một bước thì nhiều nơi phải đổi theo. `QuestTracker` chỉ báo tin, nên thêm một nơi phản ứng không phải sửa luật nhiệm vụ.' },
    { id: 'obs-c6', stage: 2, f: 'Trong game, đăng ký, hủy và báo tin là ba lệnh nào?', b: '`connect` là đăng ký. `disconnect` là hủy. `emit` là báo tin. Cả ba là của signal, cơ chế báo tin có sẵn của Godot.' },
    { id: 'obs-c8', stage: 2, f: 'Bạn sang khu vực khác. Vì sao bộ mũi tên cũ phải hủy đăng ký?', b: 'Vì `QuestTracker` vẫn còn và vẫn phát tin. Không hủy thì bộ cũ có thể vẫn bị gọi, dù không còn cần nữa.' },
  ],

  viva: [
    { id: 'obs-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Observer pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'many', label: 'Quan hệ một–nhiều: một bên đổi, nhiều bên được báo', w: 4, any: ['một nhiều', 'một đối nhiều', '1 nhiều', '1 n', 'one to many', 'nhiều đối tượng + báo', 'nhiều nơi + báo', 'nhiều bên + báo', 'nhiều đối tượng + cập nhật', 'nhiều nơi + cập nhật', 'mọi đối tượng + báo', 'thay đổi + tự động', 'thay đổi + được báo', 'thay đổi + cập nhật', 'phát tin + nhiều', 'phát tin + từng', 'đổi + notify', 'đổi + báo hết', 'notify hết', 'notify tất cả', 'notify + từng', 'báo cho tất cả', 'nhiều chỗ + đổi', 'nhiều người nghe', 'một nguồn + nhiều', 'thay đổi + biết', 'thay đổi + thông báo', 'đổi trạng thái + báo', 'đổi + các bên', 'đổi + những nơi', 'đổi + những bên', 'báo cho các observer', 'báo các observer', 'báo tới các observer', 'thay đổi + nhiều', 'đổi thì + nhiều', 'đổi là + nhiều', 'đổi + nhiều nơi', 'đổi + nhiều bên', 'đổi + nhiều chỗ', 'thay đổi + tất cả', 'đổi thì + tất cả', 'thay đổi + từng', 'thay đổi + báo cho', 'đổi thì + báo', 'mọi người + thông báo', 'mọi người + nhận tin', 'mọi người + được báo', 'đều được báo', 'đều nhận', 'báo một lượt', 'báo cho cả'], hint: 'Có bao nhiêu bên phát tin, bao nhiêu bên nhận?' },
        { id: 'reg', label: 'Subject giữ danh sách, Observer đăng ký và hủy được', w: 3, any: ['đăng ký', 'theo dõi', 'subscribe', 'attach', 'register', 'danh sách observer', 'danh sách người nghe', 'danh sách bên nhận', 'ghi danh', 'vào danh sách', 'connect', 'vào list', 'list + xin', 'giữ danh sách', 'giữ một danh sách', 'giữ list', 'danh sách + thêm', 'danh sách listener', 'list observer', 'add observer', 'danh sách các observer', 'danh sách những', 'mảng observer', 'mảng các observer'], hint: 'Làm sao Subject biết phải gọi ai?' },
        { id: 'loose', label: 'Subject không biết class cụ thể: loose coupling', w: 3, any: ['loose coupling', 'ghép nối lỏng', 'ghép lỏng', 'kết nối lỏng', 'không cần biết', 'không cần quan tâm', 'không quan tâm', 'không biết class', 'không biết lớp', 'không biết ai', 'không biết cụ thể', 'không phụ thuộc', 'interface chung', 'qua interface', 'không phải sửa subject', 'không sửa subject', 'không hay biết', 'không biết họ là ai', 'không biết bên nào', 'không biết đó là', 'kiểu chung', 'coupling thấp', 'giảm coupling', 'giảm phụ thuộc', 'ít phụ thuộc', 'không phải sửa nó', 'không biết chi tiết', 'không biết bên nhận', 'không tham chiếu', 'không biết observer', 'không cần sửa subject', 'giảm sự phụ thuộc', 'interface observer', 'không phải sửa nơi', 'không phải sửa thằng', 'không phải sửa bên phát', 'không đụng tới nơi', 'không biết là ai'], hint: 'Subject biết gì về những bên nó gọi?' },
      ],
      wrong: [
        { any: ['observer liên tục kiểm tra', 'observer kiểm tra định kỳ', 'observer hỏi liên tục', 'observer hỏi định kỳ', 'observer phải hỏi liên tục', 'observer tự đi hỏi subject'], fix: 'Đó là polling. Trong Observer, Subject chủ động báo; Observer không phải hỏi liên tục.' },
        { any: ['subject biết từng class', 'subject gọi trực tiếp từng class', 'subject biết class cụ thể của', 'subject biết class cụ thể nên', 'vì subject biết class cụ thể', 'subject phải biết class cụ thể', 'subject cần biết class cụ thể'], fix: 'Ngược lại: Subject chỉ biết kiểu chung, không biết class cụ thể.' },
      ],
      model: 'Observer dùng khi một nơi thay đổi mà nhiều nơi khác cần biết. Nơi thay đổi gọi là Subject, những nơi cần biết gọi là Observer. Subject giữ một danh sách. Ai cần tin thì đăng ký vào đó, hết cần thì hủy. Có gì mới, Subject báo cho cả danh sách, rồi mỗi bên tự lo phần mình. Subject chỉ biết họ có chung một kiểu nhận tin, không biết họ là class nào. Vì vậy thêm một bên nhận mới không phải sửa Subject.',
      memo: 'Một nơi đổi, nhiều nơi biết, không ai phải hỏi.',
      follow: [
        { miss: 'loose', q: 'Subject cần biết những gì về Observer để gọi được nó?', points: [
          { id: 'iface', label: 'Chỉ kiểu chung với phương thức nhận tin', w: 6, any: ['interface', 'kiểu chung', 'giao diện chung', 'update', 'phương thức chung', 'chữ ký', 'hàm nhận', 'signature', 'có hàm', 'có phương thức', 'có method', 'cùng kiểu', 'callable', 'đúng tham số', 'phương thức nhận'], hint: 'Mọi Observer có điểm gì giống nhau?' },
          { id: 'ocp', label: 'Nên thêm Observer không sửa Subject', w: 4, any: ['không sửa', 'không phải sửa', 'không cần sửa', 'open closed', 'ocp', 'thêm mới', 'không đổi', 'không biết class', 'không biết lớp', 'không cần biết', 'y nguyên', 'giữ nguyên', 'không phải đụng', 'không ai phải đụng', 'không đụng', 'không cần biết tên', 'không biết tên class', 'không bị sửa', 'không thay đổi', 'không ảnh hưởng', 'không có dòng nào', 'không dòng nào', 'không phải chỉnh'], hint: 'Điều đó có lợi gì khi có thêm bên nhận?' } ],
          model: 'Chỉ cần biết nó có interface chung với phương thức update. Không biết class cụ thể nên thêm Observer mới không phải sửa Subject.' },
        { q: 'Khi nào em không nên dùng Observer?', points: [
          { id: 'one', label: 'Chỉ có một bên nhận cố định', w: 5, any: ['một bên nhận', 'chỉ có một', 'chỉ một', 'một nơi', 'một người nhận', 'cố định', 'gọi thẳng', 'gọi trực tiếp', 'đúng một', 'duy nhất một', 'một thằng', 'một observer', 'một đối tượng nghe', 'gọi hàm thẳng', 'gọi hàm bình thường', 'gọi hàm trực tiếp', 'một đối một', 'một một', 'quan hệ đơn giản', 'đơn giản quá', 'duy nhất', 'chỉ có 1', 'gọi luôn', 'chắc chắn không có'], hint: 'Nếu chỉ có đúng một nơi cần biết thì sao?' },
          { id: 'order', label: 'Cần thứ tự chặt chẽ hoặc cùng thành công', w: 5, any: ['thứ tự', 'giao tác', 'transaction', 'cùng thành công', 'tuần tự', 'rollback', 'trình tự', 'trước sau', 'bước trước bước sau', 'ai trước ai sau', 'quay lui', 'hoàn tác', 'được gọi trước', 'bước sau', 'từng bước', 'lần lượt', 'xử lý trước', 'chạy trước', 'trước rồi mới', 'thành công thì mới', 'thành công mới', 'hủy cả', 'cả chuỗi', 'phải đợi', 'xong mới'], hint: 'Observer không bảo đảm điều gì?' } ],
          model: 'Khi chỉ có một bên nhận cố định thì gọi thẳng rõ hơn. Khi các bước phải chạy đúng thứ tự hoặc cùng thành công thì Observer cũng không hợp vì nó không bảo đảm điều đó.' },
      ] },
    { id: 'obs-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Observer cho phần báo tiến độ nhiệm vụ? Nếu không dùng thì sao?',
      points: [
        { id: 'why', label: 'Xong một bước thì nhiều nơi phải đổi theo', w: 3, any: ['nhiều nơi', 'nhiều chỗ', 'nhiều bên', 'nhiều phần', 'nhiều thứ', 'nhiều class', 'nhiều đối tượng', 'nhiều hệ thống', 'nhiều phản ứng', 'mấy nơi', 'mấy chỗ', 'kéo theo', 'đổi theo', 'thay đổi theo', 'cập nhật theo', 'cùng đổi', 'cùng thay đổi', 'một nhiều', 'thẻ + mũi tên', 'thẻ + âm thanh', 'mũi tên + âm thanh', 'hud + mũi tên', 'hud + âm thanh', 'giao diện + âm thanh', 'questhud + guidancewiring'], hint: 'Xong một bước nhiệm vụ, trên màn hình có những gì thay đổi?' },
        { id: 'bad', label: 'Không dùng: QuestTracker phải gọi thẳng từng nơi, thêm một nơi là phải sửa luật nhiệm vụ', w: 4, any: ['gọi thẳng', 'gọi trực tiếp', 'gọi từng', 'gọi hết', 'gọi đích danh', 'tự gọi', 'questtracker phải biết', 'questtracker phải gọi', 'tracker phải biết', 'nó phải biết', 'nó phải gọi', 'phải biết tên', 'phải nhớ', 'sửa luật nhiệm vụ', 'là phải sửa', 'lại phải sửa', 'thì phải sửa', 'phải mở', 'mở ra sửa', 'sửa đi sửa lại', 'viết cứng', 'dính chặt', 'dính vào', 'dính với', 'dính tới', 'phụ thuộc giao diện', 'phụ thuộc vào giao diện', 'bị phụ thuộc', 'dễ quên', 'dễ sót', 'không dùng lại', 'không xài lại', 'coupling cao', 'ghép chặt'], hint: 'Không có cơ chế báo tin thì ai phải gọi thẻ nhiệm vụ và mũi tên?' },
        { id: 'good', label: 'Dùng rồi: QuestTracker chỉ báo tin, thêm bên nghe không phải sửa nó', w: 3, any: ['chỉ báo', 'chỉ phát', 'chỉ cần báo', 'chỉ cần phát', 'chỉ việc báo', 'chỉ việc phát', 'chỉ lo báo', 'chỉ thông báo', 'chỉ emit', 'báo một tiếng', 'báo một lượt', 'tự nghe', 'ai cần thì', 'báo tin', 'phát tin', 'phát signal', 'đăng ký', 'connect', 'không phải sửa', 'không cần sửa', 'không sửa', 'khỏi sửa', 'khỏi phải sửa', 'giữ nguyên', 'không đụng', 'không động', 'không cần biết', 'không biết ai', 'không phải biết', 'thêm bên nghe', 'thêm observer', 'loose coupling', 'vẫn dùng lại'], hint: 'Khi đã dùng Observer, muốn thêm một nơi phản ứng thì phải đụng vào đâu?' },
      ],
      wrong: [{ any: ['observer giúp game chạy nhanh', 'để game chạy nhanh hơn', 'cho game chạy nhanh hơn', 'để chạy nhanh hơn'], fix: 'Observer không làm game nhanh hơn. Lợi ích là `QuestTracker` không phải biết ai đang nghe, nên dễ thêm bớt bên nghe.' }],
      model: 'Khi người chơi xong một bước nhiệm vụ, nhiều nơi phải đổi theo: thẻ nhiệm vụ đổi chữ, mũi tên chỉ sang chỗ mới. Nếu không dùng Observer, QuestTracker phải gọi thẳng từng nơi. Mỗi lần thêm một phản ứng, em lại phải mở luật nhiệm vụ ra sửa. Máy chủ cũng chạy luật đó mà không có màn hình, nên lời gọi thẳng sẽ hỏng. Khi dùng Observer, QuestTracker chỉ báo tin. Nơi nào cần thì tự đăng ký, còn QuestTracker giữ nguyên.',
      memo: 'Luật nhiệm vụ chỉ báo tin, ai cần thì tự nghe.',
      follow: [
        { miss: 'bad', q: 'Vậy cứ để QuestTracker gọi thẳng thẻ nhiệm vụ và mũi tên thì có gì không ổn?', points: [
          { id: 'know', label: 'QuestTracker phải biết từng nơi, thêm bớt một nơi là phải sửa nó', w: 10, any: ['phải sửa', 'phải biết', 'phải gọi', 'phải mở', 'biết từng', 'biết tên', 'phụ thuộc', 'dính', 'viết cứng', 'dễ quên', 'dễ sót', 'dễ hỏng', 'sửa luật', 'sửa questtracker', 'không dùng lại', 'khó thêm', 'khó sửa', 'dài ra'], hint: 'Mai có thêm một nơi cần biết thì phải sửa ở đâu?' } ],
          model: 'QuestTracker phải biết tên từng nơi để gọi. Thêm hay bớt một nơi là phải sửa nó, dù luật nhiệm vụ không đổi gì.' },
        { q: 'Dùng Observer ở đây thì em mất gì?', points: [
          { id: 'trace', label: 'Nhìn chỗ phát tin không thấy ai sẽ chạy', w: 6, any: ['không thấy ai', 'không biết ai', 'khó lần', 'khó tìm', 'khó theo dõi', 'khó đọc', 'khó debug', 'khó dò', 'khó hiểu', 'phải tìm', 'đi tìm', 'tìm từng', 'tìm mọi', 'không rõ ai', 'khó biết'], hint: 'Đọc dòng báo tin, em có biết ngay ai sẽ chạy không?' },
          { id: 'reg', label: 'Đăng ký muộn thì lỡ tin, quên hủy thì vẫn bị gọi', w: 4, any: ['đăng ký muộn', 'đăng ký trễ', 'đăng ký sau', 'lỡ tin', 'lỡ mất', 'lỡ những', 'mất tin', 'bỏ lỡ', 'quên hủy', 'không hủy', 'chưa hủy', 'quên disconnect', 'quên ngắt', 'vẫn bị gọi', 'gọi thừa'], hint: 'Đăng ký muộn, hoặc quên hủy đăng ký, thì sao?' } ],
          model: 'Nhìn chỗ phát tin không thấy ai sẽ chạy, nên phải tìm từng nơi đã đăng ký. Ngoài ra, ai đăng ký muộn thì lỡ tin đã phát, còn quên hủy thì vẫn bị gọi.' },
      ] },
    { id: 'obs-v2', level: 'co-ban', kind: 'khac', q: 'Observer khác Mediator ở chỗ nào? Cả hai đều giúp các đối tượng không gọi thẳng nhau.',
      points: [
        { id: 'ob', label: 'Observer: tin đi một chiều từ một nguồn tới nhiều bên', w: 4, any: ['đang theo dõi', 'một chiều', '1 chiều', 'one way', 'một nguồn', 'một nhiều', 'một subject', 'one to many', 'chỉ báo tin', 'chỉ thông báo', 'chỉ phát tin', 'một hướng', 'một nơi + nghe', 'một bên + nghe', 'phát loa', 'loan tin', 'phát thanh', 'tự phản ứng', 'tự xử lý', 'tự xử', 'tự lo', 'observer + đăng ký + nghe', 'observer + nhiều bên', 'observer + nhiều nơi', 'observer + nhiều đối tượng', 'observer + notify', 'thông báo xong', 'báo xong là', 'báo xong thì', 'phát xong là', 'subject thông báo', 'subject báo', 'từ một subject', 'báo cho các bên', 'các bên đã đăng ký', 'subject + không điều khiển', 'tự làm việc của mình', 'nghe xong tự', 'nghe xong ai', 'mỗi bên tự', 'mỗi bên nhận tự', 'mỗi người tự', 'bên nghe tự', 'nhiều thằng nghe', 'nhiều bên nghe', 'nhiều nơi nghe', 'ai lo việc nấy', 'rồi thôi', 'báo cho ai', 'không bảo ai', 'không ra lệnh', 'không quyết định', 'không điều phối', 'không có ai đứng giữa', 'chỉ báo cho', 'đã theo dõi'], hint: 'Trong Observer, tin đi theo hướng nào?' },
        { id: 'me', label: 'Mediator: trung tâm giữ luật phối hợp nhiều bên', w: 4, any: ['trung tâm', 'điều phối', 'trung gian', 'phối hợp', 'tập trung', 'giữ luật', 'qua lại', 'hai chiều', 'nhiều nhiều', 'đứng giữa', 'ở giữa', 'tổng đài', 'đạo diễn', 'chỉ huy', 'ra lệnh', 'kịch bản', 'ai làm gì', 'ai làm việc gì', 'mediator + quyết định', 'xử lý logic', 'tương tác giữa', 'logic + giữa các', 'chịu trách nhiệm', 'quy tắc', 'bước tiếp theo', 'luật chung', 'điều hòa', 'quản lý cách', 'quản lý tương tác', 'logic tương tác', 'trưởng nhóm', 'phân việc', 'giao việc', 'ra quyết định', 'quyết định thay'], hint: 'Trong Mediator, nghe tin xong thì chuyện gì xảy ra tiếp, và do ai?' },
        { id: 'both', label: 'Hai pattern hay đi chung: Mediator thường nghe tin bằng Observer', w: 2, any: ['gameplayroot', 'gameplay root', 'kết hợp', 'dùng chung', 'dùng observer', 'bằng observer', 'nhờ observer', 'đi cùng', 'phối hợp với observer', 'cùng lúc', 'nghe signal', 'dùng signal', 'không loại trừ', 'đi chung', 'xài chung', 'lấy observer', 'mượn observer', 'qua observer', 'trên observer', 'bằng signal', 'qua signal', 'đăng ký nghe', 'nghe sự kiện', 'nghe các thành viên'], hint: 'Mediator nghe các thành viên bằng cách nào?' },
      ],
      swap: 'Bạn đang nói ngược. Observer chỉ báo tin một chiều, nghe xong mỗi bên tự lo. Mediator mới là người đứng giữa và quyết định ai làm gì tiếp theo.',
      sides: [
        { name: ['observer'], says: ['đang theo dõi', 'một chiều', '1 chiều', 'một hướng', 'chỉ báo tin', 'chỉ phát tin', 'chỉ thông báo', 'chỉ báo cho', 'tự lo', 'tự xử lý', 'tự phản ứng', 'tự làm việc của mình', 'ai lo việc nấy', 'mỗi bên tự', 'mỗi bên nhận tự', 'ai nghe thì tự', 'nghe xong tự', 'nhiều thằng nghe', 'nhiều bên nghe', 'nhiều nơi nghe', 'báo tin cho nhiều', 'một nguồn', 'một nhiều', 'báo xong là', 'báo xong thì', 'rồi thôi', 'không ai ra lệnh', 'không ai quyết định', 'không có ai quyết định', 'không ra lệnh', 'không quyết định', 'không điều phối', 'không có ai đứng giữa', 'không ai đứng giữa', 'trang đơn hàng', 'bấm theo dõi', 'ai theo dõi', 'đã theo dõi', 'youtube', 'phát loa'] },
        { name: ['mediator'], says: ['đứng giữa', 'ở giữa', 'trung tâm', 'trung gian', 'trưởng nhóm', 'điều phối', 'giữ luật phối hợp', 'giữ luật chung', 'quyết định ai', 'quyết định bước', 'quyết định thay', 'ra quyết định', 'làm gì tiếp', 'ra lệnh', 'phân việc', 'giao việc', 'bảo ai làm', 'bảo họ làm', 'chỉ huy', 'đạo diễn', 'hai chiều', 'nhiều nhiều'] },
      ],
      wrong: [{ any: ['observer và mediator giống nhau', 'mediator không dùng observer', 'mediator là một loại observer', 'là một loại observer'], fix: 'Mediator giữ luật phối hợp; Observer chỉ truyền tin. Mediator có thể dùng Observer làm cách nghe.' }],
      model: 'Observer chỉ báo tin, và tin đi một chiều từ một nơi tới nhiều bên đã đăng ký. Nghe xong, mỗi bên tự lo việc của mình. Mediator thì đứng giữa nhiều bên. Các bên báo cho nó, rồi nó quyết định ai làm gì tiếp theo. Hai pattern hay đi chung, vì Mediator thường nghe tin bằng Observer. Trong đồ án, QuestTracker chỉ phát tin, không điều phối ai. GameplayRoot thì vừa nghe tin bằng signal, vừa điều phối các phần khác, nên nó có vai Mediator.',
      memo: 'Observer báo tin, Mediator ra quyết định.',
      follow: [
        { miss: 'me', q: 'Mediator biết điều gì mà Subject trong Observer không biết?', points: [
          { id: 'who', label: 'Biết các thành viên cụ thể', w: 5, any: ['biết các thành viên', 'biết từng', 'biết các đối tượng', 'biết ai', 'giữ tham chiếu', 'colleague', 'biết thành phần', 'biết các thành phần', 'đích danh', 'biết tên', 'biết cụ thể', 'cầm tham chiếu', 'tham chiếu tới', 'từng thành viên', 'các colleague', 'từng đối tượng', 'từng object', 'từng bên', 'phân biệt được', 'biến riêng', 'thành viên cụ thể', 'các thành viên', 'biết những', 'đối tượng nào', 'vai trò của'], hint: 'Mediator có tham chiếu tới ai?' },
          { id: 'rule', label: 'Biết luật phối hợp giữa họ', w: 5, any: ['luật', 'thứ tự', 'điều phối', 'phối hợp', 'bước tiếp', 'làm gì tiếp', 'quy trình', 'logic', 'kịch bản', 'làm trước', 'làm sau', 'ai trước ai sau', 'rồi mới', 'ai làm gì', 'ra lệnh', 'quy tắc', 'phải làm gì', 'trình tự'], hint: 'Nó quyết định điều gì?' } ],
          swap: 'Bạn đang nói ngược. Mediator mới biết từng thành viên và luật phối hợp. Subject chỉ có một danh sách bên nhận theo kiểu chung.',
          sides: [
            { name: ['mediator'], says: ['từng thành viên', 'các thành viên', 'biết từng', 'biết rõ', 'biết tên', 'đích danh', 'luật phối hợp', 'ai làm gì', 'làm gì tiếp', 'quyết định', 'thứ tự', 'điều phối', 'trưởng nhóm'] },
            { name: ['subject', 'observer'], says: ['danh sách', 'kiểu chung', 'interface chung', 'chỉ báo tin', 'chỉ phát tin', 'không biết', 'không cần biết', 'một chiều'] },
          ],
          model: 'Mediator biết các thành viên cụ thể và giữ luật phối hợp: ai làm gì, theo thứ tự nào. Subject chỉ biết danh sách bên nhận qua kiểu chung.' },
        { q: 'GameplayRoot nghe tin của QuestTracker, lại vừa điều phối hội thoại và chế độ chơi. Vậy nó là Mediator hay Observer?', points: [
          { id: 'two', label: 'Cả hai, tùy đang xét quan hệ nào', w: 5, any: ['cả hai', 'cả 2', 'hai vai', 'vừa là', 'đồng thời', 'tùy quan hệ', 'tùy mình', 'tùy đang xét', 'tùy góc', 'tùy theo', 'tùy vào', 'kiêm cả'], hint: 'Một class có thể có vai trong hai pattern không?' },
          { id: 'why', label: 'Với quest_updated là Observer; với phần phối hợp hội thoại, chế độ là Mediator', w: 5, any: ['quest_updated', 'nghe signal', 'nhận signal', 'nghe tin', 'nhận tin', 'questtracker + nghe', 'hội thoại', 'điều phối', 'phối hợp', 'lời thoại', 'đứng giữa', 'nói chuyện với npc', 'luồng nói chuyện', 'sắp xếp', 'điều khiển + hội thoại'], hint: 'Nó làm gì khi nhận tin, và nó phối hợp những ai?' } ],
          model: 'Cả hai, tùy quan hệ đang xét. Khi nhận quest_updated từ QuestTracker, nó là Observer. Khi phối hợp hội thoại, chế độ điều khiển và nhân vật, nó là Mediator.' },
      ] },
    { id: 'obs-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Observer ở đâu? Ai phát tin, ai nghe tin, và họ đăng ký bằng cách nào?',
      points: [
        { id: 'subj', label: 'Subject là QuestTracker', w: 3, any: ['questtracker', 'quest tracker', 'quest_tracker'], hint: 'Class nào giữ luật nhiệm vụ?' },
        { id: 'sig', label: 'Phát tin bằng signal: quest_started, quest_updated, quest_completed', w: 2, any: ['signal', 'quest_updated', 'quest_completed', 'quest_started', 'emit', 'tín hiệu', 'phát sự kiện', 'rung chuông'], hint: 'QuestTracker phát tin bằng cơ chế gì của Godot?' },
        { id: 'obs', label: 'Nêu ít nhất hai Observer', w: 3, any: ['questhud + guidancewiring', 'questhud + uiaudio', 'questhud + serverprogress', 'questhud + welcomewiring', 'questhud + gateopening', 'guidancewiring + uiaudio', 'guidancewiring + serverprogress', 'uiaudio + serverprogress', 'thẻ nhiệm vụ + mũi tên', 'thẻ nhiệm vụ + âm thanh', 'mũi tên + âm thanh', 'quest hud + guidance', 'quest hud + ui audio', 'questhud + gameplayroot + lời thoại', 'questhud + gameplayroot + thoại', 'hud + guidance', 'hud + mũi tên', 'hud + âm thanh', 'hud + audio', 'hud + chỉ đường', 'hud + serverprogress', 'mũi tên + serverprogress', 'thẻ quest + mũi tên', 'cái thẻ + mũi tên', 'thẻ quest + âm thanh', 'cái thẻ + âm thanh', 'giao diện + âm thanh', 'giao diện + chỉ đường', 'giao diện + mũi tên', 'thẻ nhiệm vụ + chỉ đường', 'âm thanh + chỉ đường'], hint: 'Xong một bước, những phần nào trên màn hình thay đổi?' },
        { id: 'wire', label: 'Đăng ký bằng connect; GameplayRoot tạo QuestTracker và đưa cho họ', w: 2, any: ['connect', 'bind', 'composition root', '_ready', 'gameplayroot tạo', 'gameplayroot nối', 'gameshell', 'nối dây', 'lắp ráp', 'kết nối + gameplayroot', 'kết nối + gameshell', 'lúc khởi động', 'lúc khởi tạo'], hint: 'Ai đưa QuestTracker cho QuestHud, và lệnh nào đăng ký?' },
      ],
      wrong: [{ any: ['questhud là subject', 'subject là questhud', 'gameplayroot là subject', 'subject là gameplayroot', 'uiaudio là subject', 'questtracker là observer', 'hud là subject', 'subject là hud', 'questhud là nơi phát', 'hud phát tin', 'questhud phát signal', 'guidancewiring phát tin', 'questtracker là bên nghe'], fix: 'Subject là `QuestTracker`, nơi thay đổi xảy ra và nơi gọi `emit`. `QuestHud`, `GuidanceWiring`, `UiAudio` là Observer.' }],
      model: 'Observer nằm ở phần báo tiến độ nhiệm vụ. Subject là QuestTracker: nó giữ luật nhiệm vụ và báo tin bằng signal, cơ chế có sẵn của Godot. Khi xong một bước, QuestHud nghe tin rồi đổi thẻ nhiệm vụ, GuidanceWiring nghe tin rồi chỉ mũi tên sang chỗ mới. Phần âm thanh và máy chủ cũng nghe tin khi xong cả nhiệm vụ. GameplayRoot tạo QuestTracker rồi đưa cho thẻ và mũi tên, sau đó họ tự đăng ký bằng lệnh connect.',
      memo: 'QuestTracker phát tin, thẻ nhiệm vụ và mũi tên nghe.',
      follow: [
        { miss: 'obs', q: 'Xong một bước nhiệm vụ, kể hai nơi phản ứng và mỗi nơi làm gì?', points: [
          { id: 'h', label: 'QuestHud đổi thẻ nhiệm vụ', w: 5, any: ['questhud', 'quest hud', 'thẻ nhiệm vụ', 'hud', 'thẻ quest', 'cái thẻ', 'thẻ mục tiêu', 'tấm thẻ', 'đổi thẻ', 'trên thẻ', 'lên thẻ', 'nội dung thẻ', 'giao diện nhiệm vụ', 'bảng nhiệm vụ', 'nội dung nhiệm vụ', 'giao diện + cập nhật', 'mục tiêu mới + màn hình'], hint: 'Góc trên bên trái màn hình có gì đổi?' },
          { id: 'g', label: 'GuidanceWiring đổi mũi tên, bản đồ hoặc GameplayRoot phát lời thoại', w: 5, any: ['guidancewiring', 'guidance', 'mũi tên', 'chỉ đường', 'bản đồ', 'lời thoại', 'gameplayroot', 'minimap'], hint: 'Người chơi biết đi đâu tiếp nhờ gì?' } ],
          model: 'QuestHud đổi nội dung thẻ nhiệm vụ và nhấp nháy. GuidanceWiring tính lại mục tiêu, đổi mũi tên chỉ đường và dấu trên bản đồ.' },
        { q: 'Khi người chơi sang khu vực khác, bộ mũi tên cũ hủy đăng ký. Nếu quên thì sao?', points: [
          { id: 'still', label: 'Bộ cũ vẫn được báo và vẫn chạy', w: 6, any: ['vẫn bị gọi', 'vẫn được gọi', 'vẫn được báo', 'vẫn nhận', 'vẫn nghe', 'vẫn chạy', 'còn bị gọi', 'còn được báo', 'gọi thừa', 'chạy thừa', 'báo thừa', 'gọi hai lần', 'chạy hai lần', 'chạy nhiều lần', 'hai bộ', 'cả bộ cũ', 'gọi lặp', 'mũi tên sai', 'chỉ sai', 'tốn bộ nhớ'], hint: 'Lần báo tin sau, bộ cũ có bị gọi không?' },
          { id: 'long', label: 'Vì QuestTracker vẫn còn, và danh sách vẫn có bộ cũ', w: 4, any: ['questtracker vẫn', 'questtracker còn', 'questtracker sống', 'quest tracker vẫn', 'vẫn còn trong danh sách', 'vẫn nằm trong danh sách', 'còn trong danh sách', 'danh sách vẫn', 'danh sách còn', 'sống lâu', 'không mất', 'không tự quên', 'vẫn phát tin', 'vẫn báo tin', 'vẫn giữ', 'chưa ra khỏi danh sách', 'chưa hủy'], hint: 'Đổi khu vực thì `QuestTracker` có mất theo không?' } ],
          model: 'Bộ cũ còn đó thì vẫn nằm trong danh sách, nên lần sau có tin nó vẫn bị gọi dù không ai cần nữa. QuestTracker sống lâu hơn một khu vực, vì vậy game gọi disconnect cho bộ cũ rồi mới tạo bộ mới.' },
      ] },
    { id: 'obs-v4', level: 'ung-dung', s: 'advance', q: 'Đọc `_advance()`: giải thích từng bước, và vì sao thứ tự các dòng lại quan trọng?',
      points: [
        { id: 'order', label: 'Áp thưởng và ghi trạng thái trước, phát signal sau', w: 4, any: ['trước khi emit', 'trước khi phát', 'rồi mới emit', 'rồi mới phát', 'xong mới phát', 'xong mới emit', 'sau đó mới phát', 'sau đó mới emit', 'emit sau', 'phát sau', 'cập nhật trước', 'ghi trước', 'state trước', 'trạng thái trước', 'lưu + mới bắn', 'lưu + mới phát', 'lưu + mới emit', 'lưu + mới báo', 'ghi + mới bắn', 'ghi + mới phát', 'ghi + mới emit', 'ghi + mới báo', 'gán + mới phát', 'gán + mới bắn', 'gán + mới emit', 'cập nhật + mới phát', 'cập nhật + mới bắn', 'cập nhật + mới emit', 'trên dòng emit', 'trước dòng emit', 'trước emit', 'trước khi bắn', 'trước khi báo', 'trước khi gọi emit', 'trước lúc emit', 'trước signal', 'lưu trước', 'gán trước', 'ghi xong', 'lưu xong', 'gán xong', 'cập nhật xong', 'sau khi ghi', 'sau khi lưu', 'sau khi gán', 'sau khi cập nhật', 'đổi xong mới', 'gán + rồi phát', 'ghi + rồi phát', 'lưu + rồi phát', 'cập nhật + rồi phát', 'gán + rồi emit', 'ghi + rồi emit', 'lưu + rồi emit', 'cập nhật + rồi emit', 'gán + rồi bắn', 'ghi + rồi bắn', 'lưu + rồi bắn', 'chưa cập nhật + đọc'], hint: 'So vị trí của dòng ghi `state` với dòng `emit`.' },
        { id: 'branch', label: 'Hết bước thì quest_completed, còn bước thì quest_updated', w: 3, any: ['một trong hai', 'hết bước + còn bước', 'bước cuối + quest_completed', 'quest_completed + quest_updated + nếu', 'quest_completed + quest_updated + hết bước', 'quest_completed + quest_updated + còn bước', 'quest_completed + quest_updated + ngược lại', 'quest_completed + quest_updated + nhánh', 'completed + updated + nếu', 'completed + updated + hết bước', 'completed + updated + còn', 'completed + updated + ngược lại', 'completed + updated + nhánh', 'còn bước + completed', 'còn bước + hoàn thành', 'hoàn thành + completed + updated', 'hoàn thành + quest_completed + quest_updated'], hint: 'Hai nhánh `if/else` phát signal nào?' },
        { id: 'blind', label: 'Hàm không nhắc tới giao diện hay class nào nghe', w: 3, any: ['không biết ai', 'không hề biết', 'không biết questhud', 'không biết hud', 'không biết observer', 'không biết các observer', 'không biết bên', 'không biết class', 'không biết lớp', 'không nhắc', 'không gọi trực tiếp', 'không gọi thẳng', 'không gọi hud', 'không đụng', 'không phụ thuộc', 'không quan tâm', 'loose coupling', 'không có giao diện', 'không có tên', 'không thấy hud', 'không có hud', 'không thấy giao diện', 'không thấy tên', 'không có chữ', 'không thấy chữ', 'không có dòng nào', 'không có tên class', 'ai nghe thì nghe', 'không ràng buộc', 'không dính', 'không tham chiếu', 'không biết giao diện', 'không gọi giao diện', 'không gọi tới giao diện', 'không liên quan tới giao diện', 'độc lập với giao diện', 'không có lời gọi', 'chỉ biết dữ liệu', 'không liên quan'], hint: 'Trong hàm có tên class giao diện nào không?' },
      ],
      wrong: [{ any: ['cả hai signal đều được phát', 'phát quest_updated rồi quest_completed', 'nó phát cả hai signal', 'hàm phát cả hai signal', 'thì phát cả hai signal', 'luôn phát cả hai signal', 'đầu tiên nó emit', 'đầu tiên hàm emit', 'đầu tiên là emit'], fix: 'Một lần gọi chỉ vào một nhánh: còn bước thì `quest_updated`, hết bước thì `quest_completed`. Trạng thái luôn được ghi trước khi phát.' }],
      model: 'Đầu tiên hàm áp phần thưởng của bước vừa xong, rồi tính số bước mới. Nếu hết bước, nó ghi trạng thái COMPLETED và phát quest_completed; nếu còn, nó ghi số bước mới và phát quest_updated. Trạng thái luôn được ghi trước khi emit, vì observer như QuestHud sẽ hỏi lại ngay bước hiện tại. Hàm không nhắc tới giao diện hay âm thanh, nên nó không biết ai đang nghe. Ba dòng cuối dành cho bước chụp ảnh: đủ ảnh từ trước thì đi tiếp luôn.',
      memo: 'Ghi xong mới báo; mỗi lần một tin.',
      follow: [
        { miss: 'order', q: 'Nếu phát quest_updated trước rồi mới ghi số bước thì hỏng gì?', points: [
          { id: 'old', label: 'Observer đọc phải trạng thái cũ', w: 6, any: ['dữ liệu cũ', 'trạng thái cũ', 'bước cũ', 'nội dung cũ', 'giá trị cũ', 'state cũ', 'chưa cập nhật', 'lỗi thời', 'chưa tăng', 'chưa ghi', 'chưa gán', 'chưa đổi', 'chưa kịp', 'bước trước', 'bước vừa xong', 'bước vừa làm', 'mục tiêu cũ', 'số cũ', 'thông tin cũ', 'trễ một nhịp', 'chưa thay đổi', 'chưa được cập nhật', 'chưa được ghi', 'vẫn là bước', 'vẫn hiện', 'vẫn hiển thị', 'sai bước', 'dữ liệu chưa', 'đọc sai', 'lấy sai', 'đọc nhầm', 'lấy nhầm', 'hiển thị sai'], hint: 'Lúc đó `current_objective()` trả về bước nào?' },
          { id: 'who', label: 'Vì QuestHud hoặc GuidanceWiring hỏi lại ngay khi nhận tin', w: 4, any: ['questhud', 'guidancewiring', 'hỏi lại', 'gọi lại', 'pull', 'current_objective', 'active_objective', 'đồng bộ', 'thẻ nhiệm vụ', 'mũi tên', 'hud', 'đọc lại', 'hỏi ngược', 'hỏi tracker', 'giao diện', 'lấy lại', 'truy vấn', 'lấy dữ liệu'], hint: 'Observer nào hỏi ngược lại Subject?' } ],
          model: 'QuestHud nhận tin là gọi current_objective ngay. Nếu số bước chưa ghi, nó đọc trạng thái cũ và thẻ vẫn hiện bước vừa xong. Mũi tên của GuidanceWiring cũng chỉ sai chỗ.' },
        { q: '`emit()` chạy đồng bộ hay bất đồng bộ? Điều đó ảnh hưởng gì?', points: [
          { id: 'sync', label: 'Đồng bộ: gọi hết các hàm đã nối rồi mới chạy tiếp', w: 6, any: ['là đồng bộ', 'chạy đồng bộ', 'gọi đồng bộ', 'emit đồng bộ', 'mặc định đồng bộ', 'dạ đồng bộ', 'lần lượt', 'ngay lập tức', 'chạy xong mới', 'gọi xong mới', 'xong hết mới', 'tại chỗ', 'là synchronous', 'chạy synchronous', 'dạ synchronous', 'như gọi hàm', 'giống gọi hàm', 'gọi hàm bình thường', 'xong hết thì mới', 'xong thì mới', 'chạy xong hết', 'chưa trả về', 'thì đồng bộ', 'nó đồng bộ', 'cùng luồng', 'tuần tự', 'rồi mới chạy dòng', 'rồi mới chạy tiếp', 'rồi mới xuống', 'rồi mới tới dòng', 'mới chạy tiếp', 'mới tiếp tục', 'gọi ngay', 'chạy ngay', 'thực hiện ngay', 'chạy liền'], hint: 'Dòng sau `emit` chạy trước hay sau các observer?' },
          { id: 'eff', label: 'Observer chậm làm chậm Subject; muốn hoãn thì call_deferred', w: 4, any: ['call_deferred', 'chậm', 'chặn', 'treo', 'giật', 'defer', 'hoãn lại', 'muốn hoãn', 'cần hoãn', 'hoãn sang', 'để hoãn', 'phải đợi', 'phải chờ', 'khựng', 'đứng hình', 'lag', 'tụt fps', 'deferred', 'connect_deferred', 'giảm fps', 'hiệu năng', 'tốn thời gian', 'việc nặng'], hint: 'Nếu một observer chạy rất lâu thì sao? Game hoãn việc bằng hàm gì?' } ],
          model: 'Mặc định là đồng bộ: emit gọi lần lượt các hàm đã nối, xong hết mới chạy dòng tiếp theo. Vì vậy observer chậm sẽ làm chậm cả game. Việc cần hoãn thì dùng call_deferred, như GateOpening và WelcomeWiring.',
          wrong: [{ any: ['dạ bất đồng bộ', 'là bất đồng bộ', 'emit bất đồng bộ', 'emit chạy bất đồng bộ', 'nó chạy bất đồng bộ', 'là asynchronous', 'emit chạy asynchronous', 'nó chạy asynchronous', 'đẩy qua một thread khác', 'đẩy qua thread khác', 'đẩy sang luồng khác', 'emit chạy ở luồng khác', 'emit chạy ở thread khác', 'observer chạy ở luồng khác'], fix: 'Mặc định `emit()` chạy đồng bộ, cùng luồng: các hàm đã nối chạy xong rồi mới tới dòng kế tiếp.' }] },
      ] },
    { id: 'obs-v5', level: 'tinh-huong', q: 'Tôi muốn mỗi khi người chơi xong một bước nhiệm vụ, kể cả bước cuối, điện thoại rung nhẹ. Em sửa những gì?',
      points: [
        { id: 'new', label: 'Viết một observer mới, phần rung nằm trong đó', w: 3, any: ['observer mới', 'class mới', 'lớp mới', 'thêm một class', 'thêm class', 'thêm một lớp', 'thêm observer', 'thêm một observer', 'viết hàm rung', 'tạo class', 'viết một class', 'script mới', 'file mới', 'tạo observer', 'script riêng', 'class riêng', 'file riêng', 'lớp riêng', 'class nhỏ', 'script nhỏ', 'viết thêm một class', 'viết thêm class', 'thêm script', 'thêm một script', 'node mới', 'component mới', 'viết một lớp', 'viết lớp', 'tạo một lớp', 'tạo lớp', 'tạo một script', 'tạo script', 'thêm một bên nghe', 'thêm bên nghe', 'thêm lớp', 'observer riêng', 'viết + lớp', 'lớp + rung', 'class + rung', 'script + rung', 'viết + kết nối nó'], hint: 'Code rung nên đặt ở đâu?' },
        { id: 'both', label: 'Nghe cả quest_updated và quest_completed', w: 3, any: ['quest_updated + quest_completed', 'cả hai signal', 'hai signal', '2 signal', 'updated + completed', 'cả hai tín hiệu', 'hai tín hiệu'], hint: 'Bước cuối phát signal nào?' },
        { id: 'wire', label: 'Nối dây ở composition root', w: 2, any: ['gameplayroot', 'gameshell', 'composition root', 'bind', 'nơi nối dây', 'nơi khởi tạo', '_ready'], hint: 'Ai đưa QuestTracker cho observer mới?' },
        { id: 'keep', label: 'Không sửa QuestTracker và các observer khác', w: 2, any: ['không sửa questtracker', 'không phải sửa questtracker', 'không cần sửa questtracker', 'không đụng', 'questtracker giữ nguyên', 'questtracker không đổi', 'không sửa', 'không phải sửa', 'giữ nguyên', 'không đổi', 'để yên', 'không động', 'y nguyên', 'không phải mở', 'không mở', 'không chạm', 'khỏi sửa', 'không phải đụng', 'để nguyên', 'không bị sửa', 'không thay đổi', 'không ảnh hưởng', 'không chỉnh', 'không cần chỉnh', 'như cũ', 'như ban đầu', 'không cần viết lại'], hint: 'Phần nào không phải mở ra?' },
      ],
      wrong: [
        { any: ['chỉ cần quest_updated', 'chỉ cần nghe quest_updated', 'chỉ cần connect quest_updated', 'chỉ cần nối quest_updated', 'chỉ nghe quest_updated là đủ', 'chỉ nghe quest_updated là xong'], fix: 'Bước cuối không phát `quest_updated` mà phát `quest_completed`. Chỉ nghe một signal thì bước cuối không rung.' },
        { any: ['thêm code rung vào _advance', 'em sửa _advance', 'em sửa hàm _advance', 'em gọi rung trong questtracker', 'em thêm vào questtracker', 'mở file quest_tracker + thêm', 'gọi rung ngay trong _advance'], fix: 'Đừng đưa phần rung vào `QuestTracker`: đó là luật nhiệm vụ, server cũng chạy file này.' },
      ],
      model: 'Em viết một class mới, ví dụ PhoneRumble, có hàm bind nhận QuestTracker và tự connect. Nó phải nghe cả quest_updated và quest_completed, vì bước cuối không phát quest_updated. Sau đó thêm một dòng gọi bind ở composition root, ví dụ trong GameplayRoot, cạnh dòng gọi quest_hud.bind. QuestTracker, QuestHud và các observer khác giữ nguyên. Nếu người chơi muốn tắt rung thì chỉ xử lý trong class mới này.',
      memo: 'Một observer mới, hai signal, một dòng nối dây.',
      follow: [
        { miss: 'both', q: 'Em nối vào quest_updated, chạy thử thấy bước cuối không rung. Vì sao?', points: [
          { id: 'why', label: 'Bước cuối phát quest_completed, không phát quest_updated', w: 10, any: ['quest_completed', 'completed', 'không phát quest_updated', 'nhánh khác', 'signal khác', 'tín hiệu khác', 'signal hoàn thành', 'tín hiệu hoàn thành', 'không phát updated', 'không bắn updated'], hint: 'Xem lại hai nhánh của `_advance()`.' } ],
          model: 'Vì khi hết bước, _advance vào nhánh kia và chỉ phát quest_completed. Phải nối thêm signal đó.' },
        { q: 'Vẫn phải thêm một dòng ở composition root. Vậy có còn là Open/Closed không?', points: [
          { id: 'core', label: 'QuestTracker vẫn đóng với thay đổi', w: 6, any: ['questtracker', 'subject', 'luật nhiệm vụ', 'phần lõi', 'không sửa'], hint: 'Class nào thật sự được bảo vệ khỏi thay đổi?' },
          { id: 'root', label: 'Composition root sinh ra để nối dây, sửa ở đó là chấp nhận được', w: 4, any: ['composition root', 'nối dây', 'nơi lắp ráp', 'nơi khởi tạo', 'gameshell', 'gameplayroot', 'chấp nhận', 'một dòng + chấp nhận', 'một dòng + nối', 'lắp ráp', 'lắp đặt', 'chỗ lắp', 'chỗ nối', 'nơi nối', 'nơi tạo đối tượng', 'sinh ra là để', 'sinh ra để', 'lắp ghép', 'chỗ khởi tạo'], hint: 'Việc của composition root là gì?' } ],
          model: 'Có, xét với QuestTracker: thêm phản ứng mà không sửa luật nhiệm vụ. Composition root sinh ra để nối dây, nên thêm một dòng ở đó là chấp nhận được.' },
      ] },
    { id: 'obs-v6', level: 'tinh-huong', s: 'links', q: 'Giả sử sau vài lần ra vào tòa A, mỗi lần người chơi tới gần cổng, một hàm xử lý lại chạy hai, ba lần. Em đoán lỗi ở đâu, và game đang phòng lỗi này thế nào?',
      points: [
        { id: 'cause', label: 'Kết nối cũ chưa ngắt nên bị nối chồng', w: 4, any: ['chưa ngắt', 'không ngắt', 'quên ngắt', 'quên disconnect', 'chưa disconnect', 'không disconnect', 'chưa hủy', 'quên hủy', 'không hủy', 'nối chồng', 'nối nhiều lần', 'nối lại nhiều lần', 'connect nhiều lần', 'connect lại', 'kết nối trùng', 'đăng ký trùng', 'đăng ký nhiều lần', 'kết nối thừa', 'kết nối cũ', 'chưa gỡ', 'không gỡ', 'quên gỡ', 'connect thêm', 'connect tiếp', 'nối thêm', 'nối tiếp vào', 'dây cũ', 'connection cũ', 'còn nguyên', 'rò kết nối', 'chồng lên', 'đăng ký thêm', 'đăng ký lại', 'bind lại', 'kết nối thêm', 'kết nối lại', 'không xóa', 'chưa xóa', 'nhiều kết nối', 'kết nối bị lặp', 'kết nối bị trùng', 'kết nối chồng', 'kết nối bị chồng', 'được nối + nhiều lần', 'bị nối + nhiều lần', 'connect + nhiều lần', 'kết nối + nhiều lần', 'đăng ký + nhiều lần', 'bind_level + nhiều lần'], hint: 'Mỗi lần vào level có thêm gì vào signal?' },
        { id: 'life', label: 'Vì một bên sống lâu hơn level (campus được giữ lại, QuestTracker sống mãi)', w: 2, any: ['sống lâu', 'vòng đời', 'cache', 'giữ lại', 'không bị xóa', 'vẫn còn', 'tồn tại', 'dùng lại campus', 'lifetime', 'không bị hủy', 'dùng lại', 'không bị free', 'không free', 'được cất', 'vẫn sống', 'giữ campus', 'không hủy campus', 'giải phóng', 'tái sử dụng', 'giữ trong bộ nhớ', 'không bị xoá', 'sống xuyên', 'giữ nguyên campus'], hint: 'Khi vào tòa A, campus bị xóa hay được giữ?' },
        { id: 'fix', label: 'Ngắt trước khi nối level mới: LevelLinks.clear(), GuidanceWiring.release()', w: 4, any: ['levellinks', 'level links', 'clear', 'release', '_unbind_level', 'ngắt hết', 'ngắt trước', 'ngắt tất cả', 'ngắt mọi', 'disconnect trước', 'disconnect hết', 'hủy đăng ký trước', 'gỡ sạch', 'gỡ hết', 'gỡ trước', 'disconnect sạch', 'ngắt các', 'ngắt toàn bộ', 'ngắt kết nối trước', 'ngắt kết nối khi', 'gỡ các kết nối', 'gỡ toàn bộ', 'xóa các kết nối', 'hủy các kết nối', 'hủy hết', 'xóa hết kết nối'], hint: '`bind_level()` gọi hàm nào đầu tiên?' },
      ],
      wrong: [{ any: ['do emit nhiều lần', 'do phát signal nhiều lần', 'là lỗi của godot', 'do lỗi của godot', 'do signal của godot', 'em sẽ thêm biến đếm', 'em thêm biến đếm', 'thêm biến đếm để chặn'], fix: 'Signal vẫn phát một lần. Hàm chạy nhiều lần vì trong danh sách có nhiều kết nối. Sửa ở chỗ nối và ngắt, không chặn bằng biến đếm.' }],
      model: 'Khả năng cao là kết nối cũ chưa ngắt. Campus được giữ lại khi người chơi vào tòa A, nên lúc quay ra, bind_level nối thêm lần nữa vào đúng các node cũ. Hàm thường thì Godot báo lỗi đã nối, còn lambda ở cổng thì danh sách có hai bản nên chạy hai lần. Game phòng bằng LevelLinks: mọi kết nối tới level đi qua link để được ghi nhớ, rồi clear ngắt hết trước khi nối level mới. Với QuestTracker, GuidanceWiring có release. Test đổi level còn đếm số kết nối trước và sau phải bằng nhau.',
      memo: 'Nối theo level thì phải ngắt theo level.',
      follow: [
        { miss: 'cause', q: 'Signal chỉ phát một lần, sao hàm lại chạy ba lần?', points: [
          { id: 'list', label: 'Danh sách kết nối có ba mục', w: 10, any: ['ba kết nối', '3 kết nối', 'nhiều kết nối', 'danh sách', 'nối ba lần', 'nối nhiều lần', 'connect nhiều', 'đăng ký ba', 'đăng ký nhiều', 'trùng', 'nối chồng', 'ba dây', 'ba connection', '3 connection', 'nhiều connection', 'từng connection', 'nhiều dây', 'list + ba', 'list + nhiều', 'nối thêm', 'connect thêm', 'dây cũ', 'số kết nối', 'đăng ký thêm', 'kết nối giống nhau', 'kết nối thêm', 'connection + ba', 'được nối + lần', 'bị nối + lần', 'kết nối + lần', 'đăng ký + ba lần'], hint: '`emit` duyệt qua cái gì?' } ],
          model: 'Vì emit duyệt danh sách kết nối, mà danh sách đang có ba mục do mỗi lần vào level lại nối thêm một lần.' },
        { q: 'Nối đúng một hàm của cùng một đối tượng hai lần thì Godot làm gì? Còn lambda thì sao?', points: [
          { id: 'same', label: 'Cùng hàm, cùng đối tượng: báo lỗi đã nối, không nhân đôi', w: 5, any: ['báo lỗi', 'already connected', 'đã nối', 'đã kết nối', 'không cho', 'từ chối', 'không thêm', 'connect rồi', 'nối rồi', 'in lỗi', 'is already', 'bỏ qua', 'chỉ giữ một', 'báo error', 'cảnh báo', 'thông báo lỗi', 'không nối thêm', 'chỉ có một kết nối', 'phát hiện trùng', 'bị lỗi'], hint: 'Godot có nhận ra kết nối trùng không?' },
          { id: 'lam', label: 'Lambda tạo mới mỗi lần nên bị nhân đôi', w: 5, any: ['lambda + mới', 'lambda + khác', 'lambda + đôi', 'lambda + trùng', 'lambda + không nhận ra', 'lambda + vẫn', 'lambda + chạy hai lần', 'lambda + đúp', 'lambda + mỗi lần', 'lambda + riêng', 'lambda + nhiều lần', 'lambda + không phát hiện', 'lambda + nhân'], hint: 'Hai lambda viết giống nhau có phải là một không?' } ],
          model: 'Cùng một hàm của cùng đối tượng thì Godot báo lỗi đã kết nối và không thêm. Nhưng lambda được tạo mới mỗi lần nên được coi là khác nhau và chạy hai lần. bind_level có nối lambda, nên cần LevelLinks.' },
      ] },
    { id: 'obs-v7', level: 'phan-bien', kind: 'bay', q: 'Tôi không thấy class Subject hay interface Observer nào. Các em chỉ dùng signal có sẵn của Godot, vậy đâu phải là áp dụng pattern?',
      points: [
        { id: 'map', label: 'Signal có đủ cơ chế: connect đăng ký, disconnect hủy, emit báo tin', w: 4, any: ['vai trò vẫn đủ', 'vẫn đủ vai', 'attach', 'connect + emit', 'connect + disconnect', 'danh sách observer', 'cơ chế đăng ký', 'tương đương', 'tương ứng', 'cài sẵn', 'dựng sẵn', 'hiện thực sẵn', 'hỗ trợ sẵn', 'engine làm', 'engine + sẵn', 'làm sẵn', 'viết sẵn', 'làm giùm', 'connect + đăng ký', 'connect + subscribe', 'connect là', 'emit + notify', 'signal + giữ danh sách', 'signal + giữ list', 'có đủ', 'cung cấp sẵn', 'engine cung cấp', 'godot cung cấp', 'tích hợp sẵn', 'cài đặt sẵn', 'danh sách + signal', 'cơ chế của observer', 'cơ chế observer', 'hiện thực'], hint: 'Signal có sẵn những lệnh nào để đăng ký, hủy và báo tin?' },
        { id: 'intent', label: 'Ý định đúng: một–nhiều, Subject không biết bên nhận', w: 4, any: ['ý định', 'mục đích', 'bản chất', 'vai trò', 'không biết hud', 'tracker không biết', 'một nhiều', 'one to many', 'không biết ai', 'không biết questhud', 'không biết bên nhận', 'không biết các observer', 'không phụ thuộc', 'loose coupling', 'không nhắc', 'tinh thần', 'các vai', 'đủ vai', 'nhiều nơi nghe', 'nhiều bên nghe', 'nhiều bên khác', 'không biết nơi', 'không biết bên', 'không hề biết', 'không hề nhắc', 'không phải tên class', 'không phải là tên class', 'không ở tên', 'cách dùng', 'một đối tượng thay đổi', 'nhiều đối tượng + biết', 'không tham chiếu', 'không nằm ở tên', 'quan hệ giữa'], hint: 'Pattern được nhận ra nhờ tên class hay nhờ điều gì?' },
        { id: 'design', label: 'Nhóm vẫn phải thiết kế: phát tin gì, lúc nào, ai nối, ai ngắt', w: 2, any: ['nhóm quyết định', 'nhóm vẫn', 'nhóm tự', 'nhóm chọn', 'em chọn', 'phải thiết kế', 'thiết kế signal', 'tách luật', 'pd 001', 'quy ước', 'không viết lại', 'viết lại là thừa', 'không cần viết lại', 'khai báo ba signal', 'ai nối', 'tụi em quyết', 'tụi em tự', 'tụi em chọn', 'bọn em tự', 'bọn em chọn', 'của tụi em là', 'của nhóm là', 'của bọn em là', 'tách quest', 'tách nhiệm vụ', 'bắn lúc nào', 'phát lúc nào', 'phát khi nào', 'signal nào + lúc nào', 'nhóm thiết kế', 'nhóm em thiết kế', 'nhóm em quyết', 'nhóm em chọn', 'nhóm em tự', 'em quyết định', 'tự định nghĩa', 'nhóm phải'], hint: 'Godot có tự quyết định khi nào phát `quest_updated` không?' },
      ],
      wrong: [{ any: ['đúng là không phải observer', 'thầy nói đúng, không phải', 'không áp dụng pattern nào', 'vì có dùng signal nên là observer', 'tại vì có dùng signal nên', 'cứ có signal là observer'], fix: 'Đừng nhượng bộ, cũng đừng nói “có signal là có Observer”. Hãy chỉ ra vai trò: `QuestTracker` phát, nhiều bên nghe, `QuestTracker` không biết họ.' }],
      model: 'Thưa thầy, pattern được nhận ra ở vai trò, không ở tên class. Signal là cơ chế Observer làm sẵn: connect là đăng ký, disconnect là hủy, emit là báo tin, còn danh sách bên nghe thì signal tự giữ. QuestTracker là nơi phát tin, có nhiều bên nghe và nó không biết họ là ai. Phần nhóm tự thiết kế là tách luật nhiệm vụ khỏi giao diện, chọn phát tin nào và phát lúc nào. Godot đã có cơ chế rồi nên viết lại một class Subject riêng là thừa.',
      memo: 'Godot cho cơ chế, nhóm quyết định vai trò.',
      follow: [
        { miss: 'intent', q: 'Vậy cứ có signal là có Observer à? Dựa vào đâu em nói đây là Observer?', points: [
          { id: 'one', label: 'Một nguồn thay đổi, nhiều bên phản ứng', w: 5, any: ['một nhiều', 'nhiều bên', 'nhiều nơi', 'nhiều observer', 'nhiều class', 'questhud', 'guidancewiring', 'sáu bên', 'sáu class', 'sáu observer', 'sáu nơi', 'bảy bên', 'bảy class', 'bảy observer', 'bảy nơi', 'nhiều thằng', 'nhiều chỗ', 'nhiều đối tượng', 'nhiều người nghe', 'cùng phản ứng', 'hud + âm thanh', 'hud + chỉ đường', 'một đối tượng thay đổi', 'đều phải biết', 'đều cập nhật', 'đều phản ứng', 'giao diện + âm thanh', 'giao diện + chỉ đường', 'nhiều thành phần', 'nhiều hệ thống', 'kéo theo nhiều'], hint: 'Có bao nhiêu class nghe QuestTracker?' },
          { id: 'blind', label: 'QuestTracker không biết bên nhận', w: 5, any: ['questtracker không biết', 'nó không biết', 'không biết ai', 'không biết class', 'không biết lớp', 'không biết bên', 'không biết các', 'không phụ thuộc', 'không nhắc', 'không gọi trực tiếp', 'không gọi thẳng', 'dùng lại', 'độc lập', 'loose coupling', 'không hề biết', 'tracker không biết', 'không ra tên', 'không có tên class', 'không kéo theo', 'không tham chiếu', 'hoàn toàn không', 'không giữ tham chiếu', 'nó không hay', 'không có tham chiếu', 'ai nhận', 'không có thông tin'], hint: 'Mở file quest_tracker.gd có thấy tên giao diện nào không?' } ],
          model: 'Không phải cứ có signal là Observer. Ở đây có một nguồn trạng thái là QuestTracker, nhiều class phản ứng khác nhau, và QuestTracker không biết class nào nên server dùng lại được.' },
        { q: 'Sao không làm một event bus toàn cục cho tiện, ai cũng phát, ai cũng nghe?', points: [
          { id: 'trace', label: 'Khó biết tin đến từ đâu, ai cũng phụ thuộc bus', w: 6, any: ['khó lần', 'khó dò', 'khó theo dõi', 'khó debug', 'khó tìm', 'không biết ai phát', 'không biết từ đâu', 'phụ thuộc bus', 'phụ thuộc vào bus', 'singleton', 'phụ thuộc + toàn cục', 'biến toàn cục', 'biến global', 'dính vào một autoload', 'phụ thuộc ẩn', 'không biết + ai bắn', 'không biết + ai phát', 'không biết + ai gửi', 'không biết + ai đang nghe', 'không biết + từ đâu', 'không rõ ai', 'debug + khó', 'debug + cực', 'debug + mệt', 'lần ngược', 'bug + mệt', 'khó kiểm soát', 'khó quản lý', 'khó xác định', 'khó biết', 'khó bảo trì', 'khó kiểm tra', 'không kiểm soát', 'không rõ nguồn', 'mọi class phụ thuộc', 'mọi thứ phụ thuộc', 'phải tìm', 'khó hiểu', 'khó nắm', 'khó hình dung'], hint: 'Khi có lỗi, em tìm bên phát bằng cách nào?' },
          { id: 'pd', label: 'Dự án cấm bằng quyết định PD-001: nối ở scene hoặc composition root', w: 4, any: ['pd 001', 'pd001', 'quyết định thiết kế', 'quy định', 'composition root', 'nối rõ ràng', 'nối trực tiếp', 'gameplayroot', 'nhiều người chơi', 'mỗi người chơi', 'dự án cấm', 'dự án + cấm', 'cấm dùng', 'cấm event bus', 'không cho phép', 'nối trong scene', 'nối ở trong scene', 'nối ở scene', 'lắp ráp', 'nhóm đã quyết', 'nhóm đã thống nhất', 'nhóm em thống nhất', 'quy tắc của dự án', 'nguyên tắc của dự án', 'tài liệu dự án', 'tài liệu thiết kế', 'quy ước'], hint: 'Tài liệu quyết định của dự án nói gì?' } ],
          model: 'Event bus toàn cục làm khó lần ai phát, ai nghe, và mọi class phụ thuộc một biến toàn cục. Quyết định PD-001 của dự án cấm việc này: signal có kiểu, nối ở scene hoặc composition root.' },
      ] },
    { id: 'obs-v8', level: 'phan-bien', s: 'hudShow', q: 'Signal đã gửi kèm `quest` và `step`, vậy sao `QuestHud` còn gọi ngược lại `QuestTracker`? Rốt cuộc là push hay pull, và như vậy có phá loose coupling không?',
      points: [
        { id: 'mix', label: 'Kết hợp cả push và pull', w: 4, any: ['cả hai', 'kết hợp', 'cả 2', 'trộn', 'vừa push', 'vừa đẩy', 'nửa push', 'push và pull', 'push với pull', 'push lẫn pull', 'push cộng pull', 'cả push', 'phần push + phần pull', 'push rồi + pull', 'push + pull + một phần', 'nửa này', 'nửa kia', 'nửa nọ', 'hybrid', 'gửi + hỏi thêm', 'gửi + hỏi lại', 'gọi là lai', 'dạng lai', 'lai giữa', 'signal đẩy + hỏi', 'signal đẩy + gọi lại', 'signal đẩy + kéo', 'đẩy dữ liệu + hỏi', 'đẩy thông tin + hỏi', 'đẩy quest + hỏi', 'pha trộn', 'một phần là push', 'push nhưng', 'push rồi'], hint: 'Phần nào được gửi kèm, phần nào phải hỏi lại?' },
        { id: 'why', label: 'Mỗi observer cần dữ liệu khác nhau nên signal giữ gọn', w: 3, any: ['cần dữ liệu khác', 'cần khác nhau', 'nhu cầu khác', 'mỗi observer cần', 'mỗi bên cần', 'mỗi nơi cần', 'gọn', 'phần mình cần', 'không phải đổi signal', 'không phải sửa signal', 'dữ liệu thừa', 'tự lấy thêm', 'lấy thêm', 'thông tin chung', 'cái chung', 'mỗi nơi + cần', 'mỗi bên + cần', 'mỗi observer + cần', 'mỗi nơi xài', 'mỗi nơi dùng', 'mỗi bên xài', 'mỗi bên dùng', 'mỗi observer dùng', 'cần dữ liệu riêng', 'không nhét', 'thông tin khác nhau', 'dữ liệu khác nhau', 'cần thông tin khác', 'cần những dữ liệu', 'signal đơn giản', 'signal nhẹ', 'signal ổn định', 'giữ ổn định', 'không giống nhau', 'dữ liệu riêng', 'thông tin riêng', 'dữ liệu chung'], hint: 'QuestHud cần mô tả, GuidanceWiring cần vị trí. Gửi hết thì sao?' },
        { id: 'dir', label: 'Phụ thuộc chỉ một chiều: observer biết Subject, Subject không biết observer', w: 3, any: ['một chiều', '1 chiều', 'questtracker không biết', 'questtracker vẫn không biết', 'subject không biết', 'subject vẫn không biết', 'chiều ngược lại', 'không biết questhud', 'questhud biết questtracker', 'observer biết subject', 'không giữ tham chiếu', 'không tham chiếu', 'không có tham chiếu', 'không ràng buộc', 'không bị ràng buộc', 'tracker không biết', 'tracker đâu', 'tracker vẫn không biết', 'tracker + không nhắc', 'tracker + không có dòng nào', 'tracker không hề', 'không biết gì về', 'không biết tới', 'không biết giao diện', 'không phụ thuộc', 'không biết ai'], hint: 'Ai biết ai trong hai class này?' },
      ],
      wrong: [{ any: ['chỉ là push', 'hoàn toàn là push', 'chỉ là pull', 'hoàn toàn là pull', 'questtracker biết questhud'], fix: 'Signal gửi kèm `quest` là push; `current_objective()` là pull. Và `QuestTracker` không biết `QuestHud`.' }],
      model: 'Là kết hợp cả push và pull. Signal đẩy quest và số bước; QuestHud dùng quest đó rồi hỏi lại current_objective để lấy mô tả bước mới. Giữ signal gọn là hợp lý vì mỗi observer cần dữ liệu khác nhau: HUD cần mô tả, GuidanceWiring cần vị trí mục tiêu, server chỉ cần mã nhiệm vụ. Loose coupling vẫn còn, theo một chiều: QuestHud biết QuestTracker, nhưng QuestTracker không biết QuestHud. Cái giá là muốn dùng QuestHud thì phải có QuestTracker.',
      memo: 'Đẩy cái chung, kéo cái riêng.',
      follow: [
        { miss: 'mix', q: 'GuidanceWiring dùng gì từ hai tham số của quest_updated?', points: [
          { id: 'none', label: 'Không dùng tham số nào, chỉ gọi refresh()', w: 5, any: ['không dùng', 'bỏ qua', 'refresh', 'không cần', 'chẳng xài', 'không xài', 'không đọc', 'không đụng tới', 'không quan tâm tham số', 'không sử dụng', 'không dùng tới', 'không hề dùng', 'không lấy'], hint: 'Xem tên tham số trong `_on_quest_updated()`: có dấu gạch dưới ở đầu.' },
          { id: 'pull', label: 'Tự hỏi active_objective(): pull', w: 5, any: ['pull', 'active_objective', 'hỏi lại', 'tự hỏi', 'tự lấy', 'gọi lại', 'hỏi tracker', 'hỏi questtracker', 'đi hỏi', 'quay lại hỏi', 'hỏi ngược', 'tự gọi', 'tự tính', 'lấy lại', 'truy vấn', 'yêu cầu questtracker', 'từ questtracker', 'lấy mục tiêu'], hint: '`refresh()` lấy mục tiêu hiện tại từ đâu?' } ],
          model: 'Nó không dùng tham số nào. Nhận tin là gọi refresh, rồi tự hỏi active_objective của QuestTracker. Đó là pull gần như hoàn toàn.' },
        { q: 'Sao không gửi luôn mọi dữ liệu trong signal để observer khỏi gọi lại?', points: [
          { id: 'change', label: 'Thêm dữ liệu là phải sửa chữ ký và mọi hàm nhận', w: 6, any: ['sửa mọi', 'sửa tất cả', 'sửa hết', 'đổi chữ ký', 'sửa chữ ký', 'thêm tham số', 'mọi observer phải', 'sửa các observer', 'sửa theo', 'signature', 'đổi theo', 'sửa từng', 'hàm nhận + sửa', 'hàm nhận + đổi', 'mọi hàm + đổi', 'mọi hàm + sửa', 'mọi hàm nhận', 'đổi signal', 'mỗi lần thêm + hàm nhận', 'thay đổi signal', 'đổi tham số', 'sửa signal', 'mọi nơi nhận', 'tất cả nơi nhận', 'tất cả các hàm', 'phải sửa'], hint: 'Khi signal thêm tham số, ai phải sửa?' },
          { id: 'waste', label: 'Nhiều bên nhận dữ liệu không dùng', w: 4, any: ['không dùng', 'không cần', 'không cần tới', 'lãng phí', 'dữ liệu thừa', 'bị thừa', 'thừa dữ liệu', 'thừa ra', 'dư thừa', 'dữ liệu dư', 'gửi dư', 'gửi thừa', 'là phí', 'phí công', 'đâu cần', 'không xài', 'chỉ cần biết', 'không phải ai cũng', 'nào cũng cần', 'nào cũng dùng', 'không sử dụng', 'dư dữ liệu', 'vô ích', 'tối thiểu'], hint: '`UiAudio` cần mô tả bước để làm gì?' } ],
          model: 'Vì mỗi lần thêm dữ liệu phải đổi chữ ký signal và sửa mọi hàm nhận. Nhiều bên lại không dùng tới, ví dụ UiAudio chỉ cần biết nhiệm vụ đã xong.' },
      ] },
  ],

  cheat: {
    say: 'Phần báo tiến độ nhiệm vụ. Xong một bước thì `QuestTracker` phát signal. `QuestHud` nghe rồi đổi thẻ nhiệm vụ, `GuidanceWiring` nghe rồi đổi mũi tên. Hai bên tự đăng ký bằng `connect`.',
    keys: ['`connect` / `disconnect` / `emit` = attach / detach / notify', '`_advance()`: ghi trạng thái xong mới phát; còn bước → `quest_updated`, hết bước → `quest_completed`', 'Vừa push (`quest`, `step`) vừa pull (`current_objective()`)', 'Đổi level: `GuidanceWiring.release()` hủy đăng ký cũ'],
    admit: 'Khó lần luồng chạy; nạp tiến độ ghi thẳng trạng thái nên phải tự gọi `show_current()` và `refresh()`; server lưu theo giá trị trả về, không theo signal.',
    trap: '“Dùng signal có sẵn thì đâu phải pattern?” → Vai trò vẫn đủ: `QuestTracker` phát, nhiều bên nghe, nó không biết ai. Signal giữ sẵn danh sách và tự gọi từng bên.',
  },
};
