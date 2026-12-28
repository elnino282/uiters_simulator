// Lớp dành cho người mới của bài Command. Ví dụ: chỉnh ảnh có nút Hoàn tác, cùng tên class với stage1 của content/command.mjs.
export default {
  short: 'Ghi mỗi yêu cầu thành một “tờ phiếu”. Có phiếu thì cất lại được, để làm sau được, và hoàn tác được.',

  life: {
    scenes: [
      { h: 'Nói một câu, làm ngay', t: 'Bạn và Nam nhận chỉnh ảnh. Khách nói “sáng thêm 10”, bạn kéo độ sáng từ 50 lên 60. Làm xong là thôi, không ai ghi lại gì.' },
      { h: 'Khách đổi ý', t: 'Khách bảo: “Trả lại như lúc nãy”. Lúc nãy ảnh sáng bao nhiêu? Vừa rồi đã làm những gì? Lời nói xong là mất, không lần lại được.' },
      { h: 'Mỗi yêu cầu một tờ phiếu', t: 'Mỗi yêu cầu viết thành một phiếu, ghi cả độ sáng cũ. Nam giữ chồng phiếu, chỉ nói “làm đi” hoặc “trả lại đi”. Khách đổi ý thì lấy tờ trên cùng.' },
    ],
    map: [
      ['Bạn, người viết phiếu', 'Viết yêu cầu ra, ghi rõ chỉnh ảnh nào', 'Client'],
      ['Mẫu phiếu chung', 'Phiếu nào cũng có hai phần: làm và trả lại', 'Command (interface)'],
      ['Tờ phiếu tăng sáng', 'Một yêu cầu cụ thể, nhớ cả số cũ', 'ConcreteCommand'],
      ['Nam, người giữ chồng phiếu', 'Cho làm theo phiếu, rồi cất phiếu lại', 'Invoker'],
      ['Bức ảnh', 'Thứ thật sự được chỉnh', 'Receiver'],
    ],
    ask: { q: 'Khách tăng sáng, rồi xoay ảnh, rồi muốn bỏ việc vừa làm cuối cùng. Theo cách dùng phiếu, bạn làm gì?', options: [
      { t: 'Cố nhớ xem vừa rồi khách nói gì', why: 'Đó là cách cũ. Làm nhiều việc liên tiếp thì không ai nhớ nổi.' },
      { t: 'Vứt cả chồng phiếu, chỉnh lại từ ảnh gốc', why: 'Vậy thì mất luôn lần tăng sáng, trong khi khách chỉ muốn bỏ một việc.' },
      { t: 'Lấy tờ phiếu trên cùng và trả lại theo tờ đó', ok: true, why: 'Tờ trên cùng là việc làm sau cùng, tức là xoay ảnh. Tờ tăng sáng vẫn nằm yên. Đây chính là ý của Command.' } ] },
  },

  // Ý chính của `before` và `after`, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class Toolbar {
  void onClick(String button) {
    if (button.equals("brighten"))
      photo.addBrightness(10);
    if (button.equals("undo")) {
      // vừa rồi bấm gì? không ai ghi lại
    }
  }
}`,
      hot: ['photo.addBrightness(10)', '// vừa rồi bấm gì'],
      say: '`Toolbar` là thanh nút bấm. Bấm nút thì chỉnh ảnh ngay, không ghi lại, giống lời nói miệng. Đến nút Hoàn tác thì không biết phải trả lại cái gì.',
    },
    after: {
      code: `class BrightenCommand implements EditCommand {
  public void execute() { … }
  public void undo() { photo.setBrightness(before); }
}
class EditHistory {
  void run(EditCommand c) {
    c.execute();
    done.push(c);
  }
}`,
      hot: ['public void undo()', 'done.push(c)'],
      say: '`BrightenCommand` là tờ phiếu, theo mẫu chung `EditCommand`. `before` là độ sáng cũ. `EditHistory` là Nam: bảo phiếu “làm đi” (`execute`), rồi đặt lên chồng `done`. Hoàn tác thì lấy tờ trên cùng ra.',
    },
    key: 'Mỗi yêu cầu được ghi thành một object. Nói miệng thì mất, có phiếu thì cất lại, để làm sau hoặc trả lại được.',
  },

  cast: {
    boxes: [
      { story: 'Nam', does: 'Chỉ nói “làm đi” hoặc “trả lại đi”. Không cần biết trong phiếu ghi gì.', role: 'Invoker' },
      { story: 'Tờ phiếu', does: 'Ghi chỉnh ảnh nào, tăng bao nhiêu và số cũ. Trong code, phiếu tự nhờ ảnh đổi độ sáng.', role: 'Command' },
      { story: 'Bức ảnh', does: 'Nơi việc thật xảy ra, độ sáng đổi ở đây. Nó không biết gì về phiếu.', role: 'Receiver' },
    ],
    links: ['giữ', 'ghi cách chỉnh'],
    note: 'Tờ phiếu còn gọi là lệnh. Bạn, người viết phiếu, là Client. “Làm đi” trong code là `execute()`. “Trả lại đi” là `undo()`, chỉ thêm khi cần hoàn tác.',
  },

  when: {
    signs: ['Cần hoàn tác việc vừa làm.', 'Cần xếp hàng yêu cầu, gửi đi, hoặc để lát nữa mới làm.', 'Muốn người giữ yêu cầu chỉ việc bảo “làm đi”, không cần biết cách làm.'],
    why: 'Vì yêu cầu đã thành một object thì cất lại được, còn lời gọi hàm chạy xong là mất. Nơi giữ lệnh chỉ biết bảo “làm đi”. Có thêm loại lệnh mới, nó cũng không phải sửa.',
    pros: ['Hoàn tác, xếp hàng, chạy sau đều làm được.', 'Xem lại được những việc đã làm.'],
    cons: ['Mỗi loại việc là một class, nên có nhiều class hơn.', 'Muốn hoàn tác đúng thì lệnh phải nhớ số cũ, hoặc việc đó phải làm ngược lại được.'],
    not: 'Việc làm ngay, không cần cất lại và không cần hoàn tác. Khi đó gọi hàm trực tiếp dễ đọc hơn.',
  },

  versus: 'strategy',

  before: {
    code: `class Photo {
  int brightness = 50;

  void addBrightness(int n) {
    brightness = brightness + n;
  }
}

class Toolbar {
  Photo photo;

  Toolbar(Photo p) { photo = p; }

  void onClick(String button) {
    if (button.equals("brighten")) photo.addBrightness(10);
    if (button.equals("undo")) {
      // vừa rồi bấm gì? không ai ghi lại
    }
  }
}

class Main {
  public static void main(String[] args) {
    Photo photo = new Photo();
    Toolbar bar = new Toolbar(photo);
    bar.onClick("brighten");
    System.out.println("Tăng sáng: " + photo.brightness);
    bar.onClick("undo");
    System.out.println("Hoàn tác: " + photo.brightness);
  }
}`,
    read: [
      { at: 'class Photo {', to: '}', say: 'Bức ảnh. Nó nhớ độ sáng của mình, ban đầu là 50.' },
      { at: 'Photo photo;', to: 'Toolbar(Photo p)', say: 'Thanh công cụ, nơi có các nút bấm. Nó giữ thẳng bức ảnh để chỉnh.' },
      { at: 'void onClick', to: 'photo.addBrightness(10)', say: 'Bấm nút nào thì chạy câu `if` của nút đó. Nút tăng sáng gọi thẳng bức ảnh. Đây là lời nói miệng trong câu chuyện.' },
      { at: 'if (button.equals("undo"))', to: '}', say: 'Nút Hoàn tác. Chỗ này không biết viết gì, vì không có gì ghi lại việc vừa làm.' },
    ],
    run: [
      { at: 'new Photo()', say: 'Mở một bức ảnh.', vars: { 'photo.brightness': 50 } },
      { at: 'photo.addBrightness(10)', say: 'Bấm nút tăng sáng. Dòng này chạy xong là xong, không để lại dấu vết gì.', vars: { 'photo.brightness': 60 } },
      { at: 'println("Tăng sáng: "', say: 'In ra 60. Đúng.', out: 'Tăng sáng: 60' },
      { at: 'if (button.equals("undo"))', to: '}', say: 'Bấm nút Hoàn tác. Máy vào đây nhưng bên trong trống không.' },
      { at: 'println("Hoàn tác: "', say: 'Vẫn là 60, đáng lẽ phải về 50. Nhớ thêm một biến “số cũ” thì chỉ lùi được một bước. Có thêm xoay, cắt ảnh thì `Toolbar` phải nhớ đủ thứ.', out: 'Hoàn tác: 60' },
    ],
  },

  after: {
    code: `interface EditCommand { void execute(); void undo(); }

class Photo {
  int brightness = 50;
  int getBrightness() { return brightness; }
  void setBrightness(int v) { brightness = v; }
}
class BrightenCommand implements EditCommand {
  private Photo photo; private int step, before;

  BrightenCommand(Photo p, int s) { photo = p; step = s; }
  public void execute() {
    before = photo.getBrightness();
    photo.setBrightness(before + step);
  }
  public void undo() { photo.setBrightness(before); }
}
class EditHistory {
  private Deque<EditCommand> done = new ArrayDeque<>();

  void run(EditCommand c) {
    c.execute();
    done.push(c);
  }
  void undoLast() {
    if (!done.isEmpty()) done.pop().undo();
  }
}
class EditorScreen {
  Photo photo = new Photo();
  EditHistory history = new EditHistory();

  void onBrightenClick() {
    history.run(new BrightenCommand(photo, 10));
  }
}
class Main {
  public static void main(String[] args) {
    EditorScreen app = new EditorScreen();
    app.onBrightenClick();
    int now = app.photo.getBrightness();
    System.out.println("Tăng sáng: " + now);
    app.history.undoLast();
    now = app.photo.getBrightness();
    System.out.println("Hoàn tác: " + now);
  }
}`,
    read: [
      { at: 'interface EditCommand', say: 'Mẫu phiếu chung. Trong pattern, tờ phiếu gọi là lệnh (command). Class nào muốn làm lệnh thì phải có đủ hai phương thức: `execute()` là làm, `undo()` là trả lại.' },
      { at: 'class Photo {', to: 'setBrightness(int v)', say: 'Bức ảnh. Nó chỉ biết cho xem và đặt độ sáng, không biết gì về phiếu.' },
      { at: 'class BrightenCommand', to: 'BrightenCommand(Photo p', say: 'Tờ phiếu tăng sáng. Nó nhớ ba thứ: chỉnh ảnh nào (`photo`), tăng bao nhiêu (`step`), và số cũ (`before`).' },
      { at: 'public void execute()', to: '}', say: 'Làm theo phiếu: ghi số cũ lại trước, rồi mới nhờ bức ảnh đổi độ sáng.' },
      { at: 'public void undo()', say: 'Trả lại: đặt độ sáng về đúng số cũ đã ghi.' },
      { at: 'Deque<EditCommand> done', say: 'Chồng phiếu đã làm. `Deque` là một kiểu danh sách có sẵn của Java, ở đây dùng như một chồng giấy. `<EditCommand>` nghĩa là trong chồng chỉ có phiếu.' },
      { at: 'void run(EditCommand c)', to: 'done.push(c)', say: 'Người giữ phiếu: cho phiếu chạy, rồi `push`, tức là đặt nó lên trên cùng. Ở đây không có chữ `Photo` nào.' },
      { at: 'void undoLast()', to: 'done.pop()', say: 'Nếu chồng không rỗng thì `pop`, tức là lấy tờ trên cùng ra. Sau đó bảo tờ đó tự `undo()`.' },
      { at: 'class EditorScreen', to: 'history.run(', say: 'Màn hình có nút bấm. Mỗi lần bấm, nó viết một tờ phiếu mới rồi đưa cho người giữ phiếu. Nó vẫn biết `Photo`, vì phải ghi lên phiếu là chỉnh ảnh nào. Nhưng nó không tự chỉnh ảnh nữa.' },
    ],
    run: [
      { at: 'new EditorScreen()', say: 'Mở app. Ảnh sáng 50, chồng phiếu chưa có gì.', vars: { 'photo.brightness': 50, 'history.done': 'trống' } },
      { at: 'history.run(new BrightenCommand', say: 'Bấm nút tăng sáng. Một tờ phiếu mới được tạo. Ảnh chưa đổi. Số cũ cũng chưa ghi nên đang là 0.', vars: { 'phiếu.step': 10, 'phiếu.before': 0 } },
      { at: 'c.execute();', say: '`EditHistory` chỉ nói “làm đi”. Nó không biết đây là phiếu gì.' },
      { at: 'before = photo.getBrightness()', say: 'Object thật là `BrightenCommand`, nên code của nó chạy. Việc đầu tiên: ghi số cũ lên phiếu.', vars: { 'phiếu.before': 50 } },
      { at: 'photo.setBrightness(before + step)', say: '50 + 10 = 60. Bức ảnh đổi.', vars: { 'photo.brightness': 60 } },
      { at: 'done.push(c)', say: 'Cất phiếu lên chồng. Đây là điều mà cách cũ không làm được.', vars: { 'history.done': '1 phiếu tăng sáng' } },
      { at: 'println("Tăng sáng: "', say: 'In ra 60.', out: 'Tăng sáng: 60' },
      { at: 'done.pop().undo()', say: 'Bấm Hoàn tác. Lấy tờ trên cùng ra và bảo nó tự trả lại.', vars: { 'history.done': 'trống' } },
      { at: 'public void undo()', say: 'Trên phiếu ghi số cũ là 50, nên đặt ảnh về 50.', vars: { 'photo.brightness': 50 } },
      { at: 'println("Hoàn tác: "', say: 'In ra 50, đúng như lúc đầu. Bấm tăng sáng ba lần thì có ba tờ phiếu, và lùi được ba bước.', out: 'Hoàn tác: 50' },
    ],
  },

  game: {
    plain: 'Trong trận bóng rổ 1v1, mỗi giây có 60 nhịp. Mỗi nhịp, game ghi thao tác của bạn thành một “phiếu”: chạy hướng nào, giữ nút gì. Chơi qua mạng thì phiếu xếp hàng ở máy chủ. Khác câu chuyện: không có hoàn tác.',
    bridge: [
      ['Tờ phiếu (Command)', '`BrightenCommand`', '`Intent`: ghi hướng chạy và các nút đang giữ'],
      ['Bạn, người viết phiếu (Client)', '`EditorScreen`', '`LocalInput` viết phiếu cho người chơi, `AIInput` viết phiếu cho đối thủ do máy điều khiển'],
      ['Nam, người giữ phiếu (Invoker)', '`EditHistory`', 'Khi chơi qua mạng: `MatchClient` ở máy bạn đánh số phiếu rồi gửi đi, `ServerMatch` ở máy chủ xếp hàng phiếu'],
      ['Bức ảnh (Receiver)', '`Photo`', '`MatchSim`: trận đấu, nơi mọi thứ thay đổi'],
      ['“Làm đi” và “trả lại đi”', '`execute()`, `undo()`', '**Không có**. Phiếu chỉ ghi dữ liệu, `MatchSim` đọc phiếu rồi tự quyết định phải làm gì'],
    ],
    read: {
      codec: [
        { line: 42, has: 'func encode', t: 'Đổi hướng chạy và các nút của `Intent` thành một con số, gửi qua mạng cho nhẹ. Số thứ tự không nằm trong đó mà được gửi kèm bên ngoài. Các dấu `&`, `<<`, `|` chỉ là cách ghép ba phần vào một số, không cần nhớ.' },
        { line: 46, has: 'static func decode', t: 'Chiều ngược lại: đưa vào số thứ tự và con số đã nén, nhận về một `Intent`.' },
        { line: 48, has: 'intent.seq = sequence', t: 'Ghi số thứ tự lên phiếu mới dựng lại.' },
      ],
      input: [
        { line: 198, has: 'func input', t: 'Máy chủ nhận một gói từ người chơi. Trong đó có: ai gửi, số của phiếu đầu tiên, và các phiếu đã nén (`packed`).' },
        { line: 206, has: 'for index in packed.size()', t: 'Đi qua từng phiếu trong gói.' },
        { line: 210, has: 'Intent.decode(seq, packed[index])', t: 'Dựng lại `Intent` từ con số.' },
        { line: 212, has: 'queue.append(intent)', t: 'Xếp phiếu vào cuối hàng. Chưa có gì xảy ra trong trận đấu.' },
        { line: 214, has: 'while queue.size() > QUEUE_LIMIT', t: 'Hàng dài hơn 6 phiếu thì bỏ bớt phiếu cũ nhất.' },
      ],
      action: [
        { line: 620, has: 'func _start_action', t: 'Nhận một vận động viên và phiếu của người đó. `pressed` là các nút **vừa** bấm. `has_ball` là có đang cầm bóng không.' },
        { line: 621, has: 'Intent.SUPER', t: '`pressed & Intent.SUPER != 0` đọc là “vừa bấm nút SUPER”. Có bóng và đầy năng lượng thì ra cú ném đặc biệt.' },
        { line: 632, has: 'Intent.JUMP', t: 'Vừa bấm nút nhảy thì nhảy.' },
      ],
    },
    good: 'Thao tác được ghi thành phiếu nên đánh số, xếp hàng và gửi qua mạng được. Người chơi hay máy điều khiển thì trận đấu cũng đọc cùng một loại phiếu.',
    bad: 'Phím bấm gọi thẳng hàm nhảy thì chạy xong là mất. Không còn gì để đánh số, gửi đi hay xếp hàng. Đối thủ do máy điều khiển lại phải viết riêng một cách điều khiển.',
    weak: 'Game chỉ áp dụng một phần. `Intent` chỉ chở dữ liệu, loại object này gọi là DTO. Nó không có `execute()`, nên thêm hành động mới vẫn phải sửa `MatchSim`. Trận đấu cũng không có hoàn tác.',
  },

  start: 'Giống như nhắn tin nhờ bạn cùng phòng mua đồ, thay vì nói miệng. Tin nhắn thì…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'cmd-v1', text: 'Gọi hàm thì chạy xong là mất. Command biến mỗi yêu cầu thành [[một object]], gọi là lệnh. Nơi giữ lệnh là [[Invoker]]. Nó chỉ bảo lệnh chạy, [[không cần biết]] lệnh làm gì. Nơi làm việc thật là [[Receiver]]. Vì lệnh là object nên ta [[cất lại được]], rồi chạy sau hoặc hoàn tác.', extra: ['một câu if', 'xóa ngay'] },
    { id: 'cmd-v9', text: 'Chơi qua mạng thì thao tác phải [[cất lại được]] để đánh số, gửi đi và xếp hàng. Nếu phím bấm [[gọi thẳng hàm]] nhảy thì chạy xong [[là mất]]. Vì vậy mỗi nhịp, thao tác được ghi thành một phiếu [[Intent]]. Người chơi hay [[máy điều khiển]] thì trận đấu cũng đọc cùng một loại phiếu.', extra: ['một class cha', 'QuestTracker'] },
    { id: 'cmd-v3', text: 'Nhóm em áp dụng [[một phần]] Command trong trận bóng rổ 1v1. Lệnh là [[Intent]], ghi hướng chạy và các nút đang giữ. Khi chơi qua mạng, nơi xếp hàng lệnh ở server là [[ServerMatch]], tức là Invoker. Nơi đọc lệnh và thay đổi trận đấu là [[MatchSim]], tức là Receiver. Lệnh chỉ có dữ liệu, không có [[execute()]].', extra: ['đầy đủ', 'QuestTracker'] },
    { id: 'cmd-v2', text: 'Giống nhau: cả hai đều đặt một thứ vào [[class riêng]]. Command ghi [[một việc cần làm]], ví dụ tăng sáng ảnh này 10. Việc đó [[cất lại được]] để chạy sau hoặc hoàn tác. Strategy là [[một cách làm]]. Nhiều cách [[thay nhau]] cho cùng một việc, ví dụ đi học bằng xe buýt hay xe máy.', extra: ['một câu if', 'báo tin'] },
  ],
};
