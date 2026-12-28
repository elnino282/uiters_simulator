// Lớp dành cho người mới của bài Memento. Cấu trúc và giọng văn theo easy/strategy.mjs.
export default {
  short: 'Trước khi thay đổi, object tự ghi lại tình trạng của mình thành một bản chụp rồi nhờ nơi khác cất giúp. Khi cần thì dùng bản chụp đó để về như cũ.',

  life: {
    scenes: [
      { h: 'Ảnh đang đẹp', t: 'Bạn trang trí ảnh lớp: độ sáng vừa mắt, đã dán một ngôi sao. Bạn muốn dán thử chiếc mũ nhưng sợ xấu, nên nhờ Nam nhớ giúp ảnh lúc này.' },
      { h: 'Nam tự ghi', t: 'Nam ghi: “Độ sáng 5. Nhãn dán: xem trên ảnh.” Bạn dán mũ, thấy xấu, muốn quay lại. Nhưng trên ảnh giờ có cả mũ, nhìn vào không biết lúc trước có gì.' },
      { h: 'Đổi sang hộp dán kín', t: 'Lần sau, chính bạn chép lại cả tấm ảnh vào hộp rồi dán kín. Nam chỉ giữ, không mở. Thấy xấu thì bạn xin lại hộp, tự mở và làm ảnh như cũ.' },
    ],
    map: [
      ['Bạn và tấm ảnh', 'Tự chép ra bản lưu, tự làm lại theo bản lưu', 'Originator'],
      ['Hộp dán kín', 'Chứa tình trạng của ảnh lúc đó', 'Memento'],
      ['Nam', 'Giữ hộp, đưa lại khi cần, không mở ra', 'Caretaker'],
    ],
    ask: { q: 'Ảnh có thêm khung viền. Muốn bản lưu có cả viền thì ai phải làm khác đi?', options: [
      { t: 'Nam, vì Nam phải học cách ghi lại khung viền', why: 'Đó là kiểu ghi chú cũ: ảnh có thêm thứ gì thì Nam cũng phải biết thứ đó.' },
      { t: 'Cả bạn và Nam đều phải đổi cách làm', why: 'Nam chỉ giữ một cái hộp kín. Trong hộp có thêm gì thì việc của Nam vẫn vậy.' },
      { t: 'Chỉ bạn, lúc chép thì chép thêm khung viền', ok: true, why: 'Người chép và người đọc là bạn. Nam vẫn chỉ giữ hộp. Đây chính là ý của Memento.' } ] },
  },

  // Ý chính của `before` và `after`, mỗi bên tối đa 12 dòng, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class EditHistory {
  int light; List<String> stickers;

  void backup(Photo p) {
    light = p.light;
    stickers = p.stickers;
  }
}`,
      hot: ['light = p.light', 'stickers = p.stickers'],
      say: '`EditHistory` là Nam, tự ghi từng thứ của ảnh. Dòng `stickers` là câu “xem trên ảnh”: chỉ nối tới danh sách của ảnh. Ảnh dán mũ thì bản lưu cũng có mũ.',
    },
    after: {
      code: `class Photo {
  Snapshot save() { … }
  void restore(Snapshot s) { … }
}

class EditHistory {
  private Photo.Snapshot old;
  void backup(Photo p) { old = p.save(); }
  void undo(Photo p) { p.restore(old); }
}`,
      hot: ['p.save()', 'p.restore(old)'],
      say: '`Photo.Snapshot` là cái hộp, một class viết bên trong `Photo`. `save()`: ảnh tự chép mình vào hộp. `restore()`: ảnh tự mở hộp. Nam chỉ cất và đưa lại, không nhắc tới độ sáng.',
    },
    key: 'Ảnh tự chép mình vào hộp và tự đọc lại. Người giữ chỉ giữ hộp, không cần biết trong hộp có gì.',
  },

  cast: {
    boxes: [
      { story: 'Bạn và tấm ảnh', does: 'Trong chuyện bạn chép, trong code tấm ảnh tự chép mình. Khi cần thì tự mở hộp, về như cũ.', role: 'Originator' },
      { story: 'Hộp dán kín', does: 'Chứa tình trạng của ảnh lúc đó: độ sáng, các nhãn dán. Còn gọi là bản chụp.', role: 'Memento' },
      { story: 'Nam', does: 'Giữ hộp và đưa lại khi cần. Không mở ra xem.', role: 'Caretaker' },
    ],
    links: ['tự chép vào', 'gửi ở chỗ'],
    note: 'Originator là đối tượng gốc, Caretaker là người trông giữ. Chỉ ảnh mở được hộp, nên phần bên trong vẫn để `private`: class khác không đụng vào được. Đó là đóng gói.',
  },

  when: {
    signs: ['Cần quay về đúng như lúc trước, ví dụ nút Hoàn tác.', 'Không muốn để class khác tự vào bên trong object mà chép.'],
    why: 'Vì object biết rõ nhất mình có gì, nên để nó tự chụp và tự đọc lại. Sau này nó có thêm thuộc tính thì chỉ sửa ở nó, nơi giữ bản chụp không phải sửa.',
    pros: ['Quay lại được cả khi việc đã làm không làm ngược được, ví dụ làm mờ ảnh.', 'Phần bên trong object vẫn được giấu kín, tức là giữ được đóng gói.'],
    cons: ['Mỗi bản chụp là một bản sao, chụp nhiều thì tốn bộ nhớ.', 'Phải tính trước giữ mấy bản và bỏ bản nào.'],
    not: 'Việc đã làm dễ làm ngược, ví dụ cộng 5 thì trừ 5. Khi đó nhớ việc đã làm là đủ, nhẹ hơn nhiều.',
  },

  versus: 'command',

  before: {
    code: `class Photo {
  int light = 5;
  List<String> stickers = new ArrayList<>();
}

class EditHistory {
  int light; List<String> stickers;

  void backup(Photo p) {
    light = p.light;
    stickers = p.stickers;
  }
  void undo(Photo p) {
    p.light = light;
    p.stickers = stickers;
  }
}

class Main {
  public static void main(String[] args) {
    Photo photo = new Photo();
    photo.stickers.add("sao");
    EditHistory history = new EditHistory();
    history.backup(photo);
    photo.light = 9;
    photo.stickers.add("mũ");
    history.undo(photo);
    System.out.println(photo.light + " " + photo.stickers);
  }
}`,
    read: [
      { at: 'class Photo {', to: '}', say: 'Tấm ảnh nhớ hai thứ: độ sáng và danh sách nhãn dán. `List<String>` là danh sách các chuỗi chữ. `new ArrayList<>()` tạo một danh sách trống.' },
      { at: 'int light; List<String> stickers;', say: 'Tờ ghi chú của Nam. Ảnh có những gì thì ở đây phải khai báo lại từng thứ.' },
      { at: 'void backup', to: '}', say: '`backup` là lưu lại. Nam tự nhìn vào ảnh rồi chép từng thứ. Một trong hai dòng này có lỗi, lát nữa chạy thử sẽ thấy.' },
      { at: 'void undo', to: '}', say: '`undo` là hoàn tác, tức là quay về lúc trước. Nam lấy ghi chú gán ngược lại vào ảnh.' },
    ],
    run: [
      { at: 'new Photo()', say: 'Có một tấm ảnh, độ sáng 5, chưa dán gì.', vars: { 'photo.light': 5, 'photo.stickers': '[]' } },
      { at: 'photo.stickers.add("sao")', say: 'Dán ngôi sao. Ảnh đang đẹp.', vars: { 'photo.stickers': '[sao]' } },
      { at: 'light = p.light;', say: '`history.backup(photo)` chạy vào đây. Với một con số, phép gán chép hẳn giá trị sang.', vars: { 'history.light': 5 } },
      { at: 'stickers = p.stickers;', say: 'Với danh sách thì khác. Phép gán chỉ nối thêm một sợi dây tới **cùng** danh sách đó. Giống hai công tắc chung một bóng đèn ở bài nền tảng 2.', vars: { 'history.stickers': '→ danh sách của photo' } },
      { at: 'photo.light = 9', say: 'Chỉnh thử cho sáng hơn. Con số Nam đã ghi vẫn là 5.', vars: { 'photo.light': 9 } },
      { at: 'photo.stickers.add("mũ")', say: 'Dán thử chiếc mũ. Chỉ có một danh sách, nên “bản lưu” của Nam cũng có mũ luôn.', vars: { 'photo.stickers': '[sao, mũ]' } },
      { at: 'p.light = light;', say: 'Bấm hoàn tác. Độ sáng về lại 5. Đúng.', vars: { 'photo.light': 5 } },
      { at: 'p.stickers = stickers;', say: 'Nhãn dán thì lấy lại đúng danh sách đang có mũ. Không có gì thay đổi.' },
      { at: 'println(photo.light', say: 'In ra vẫn còn mũ. Hoàn tác chỉ đúng một nửa, máy cũng không báo lỗi.', out: '5 [sao, mũ]' },
    ],
  },

  after: {
    code: `class Photo {
  private int light = 5;
  private List<String> stickers = new ArrayList<>();

  void setLight(int n) { light = n; }
  void addSticker(String name) { stickers.add(name); }
  String show() { return light + " " + stickers; }

  static class Snapshot {
    private int light;
    private List<String> stickers;
  }
  Snapshot save() {
    Snapshot s = new Snapshot();
    s.light = light;
    s.stickers = new ArrayList<>(stickers);
    return s;
  }
  void restore(Snapshot s) {
    light = s.light;
    stickers = new ArrayList<>(s.stickers);
  }
}

class EditHistory {
  private Photo.Snapshot old;

  void backup(Photo p) { old = p.save(); }
  void undo(Photo p) { p.restore(old); }
}

class Main {
  public static void main(String[] args) {
    Photo photo = new Photo();
    photo.addSticker("sao");
    EditHistory history = new EditHistory();
    history.backup(photo);
    photo.setLight(9);
    photo.addSticker("mũ");
    System.out.println("Đang thử: " + photo.show());
    history.undo(photo);
    System.out.println("Hoàn tác: " + photo.show());
  }
}`,
    read: [
      { at: 'private int light = 5;', to: 'private List', say: 'Vẫn hai thứ cũ, nhưng giờ là `private`: chỉ code viết bên trong `Photo` mới đụng vào được.' },
      { at: 'void setLight', to: 'String show()', say: 'Ba việc mà bên ngoài được làm: chỉnh sáng, dán nhãn, xem ảnh.' },
      { at: 'static class Snapshot', to: '}', say: 'Cái hộp. Nó viết **bên trong** `Photo`, nên `Photo` đọc được phần `private` của nó, class khác thì không. Chữ `static` nghĩa là hộp đứng riêng, không dính vào tấm ảnh nào.' },
      { at: 'Snapshot save()', to: 'return s;', say: 'Tấm ảnh tự chép mình vào một hộp mới. `new ArrayList<>(stickers)` tạo ra danh sách **thứ hai** có cùng nội dung. Từ đây hai danh sách không dính gì tới nhau.' },
      { at: 'void restore', to: 's.stickers', say: 'Tấm ảnh tự mở hộp và chép ngược lại. Ở đây cũng tạo danh sách mới, để sau này dán thêm thì đồ trong hộp vẫn nguyên.' },
      { at: 'private Photo.Snapshot old;', say: 'Chỗ Nam giữ hộp. `Photo.Snapshot` đọc là “class `Snapshot` nằm trong `Photo`”. Nếu Nam viết `old.light` để nhìn vào hộp, Java báo lỗi ngay khi biên dịch.' },
      { at: 'void backup', to: 'void undo', say: 'Hai dòng quan trọng nhất. Cần lưu thì Nam nhờ ảnh tự chụp. Cần quay lại thì Nam đưa hộp cho ảnh tự mở. Nam không nhắc gì tới độ sáng hay nhãn dán.' },
    ],
    run: [
      { at: 'new Photo()', say: 'Vẫn tấm ảnh đó, độ sáng 5.', vars: { 'photo.light': 5, 'photo.stickers': '[]' } },
      { at: 'photo.addSticker("sao")', say: 'Dán ngôi sao.', vars: { 'photo.stickers': '[sao]' } },
      { at: 'old = p.save();', say: '`history.backup(photo)` chạy vào đây. Nam không ghi gì, chỉ nhờ ảnh tự chụp.' },
      { at: 's.light = light;', to: 's.stickers = new', say: 'Ảnh chép độ sáng vào hộp, rồi chép các nhãn dán thành một danh sách riêng.', vars: { 's.light': 5, 's.stickers': '[sao], danh sách riêng' } },
      { at: 'return s;', say: 'Hộp được trả ra. Nam cất vào biến `old`.', vars: { 's.light': null, 's.stickers': null, 'old': 'hộp: 5, [sao]' } },
      { at: 'photo.setLight(9)', to: 'photo.addSticker("mũ")', say: 'Chỉnh sáng và dán mũ. Ảnh đổi, còn đồ trong hộp không đổi, vì lần này có hai danh sách.', vars: { 'photo.light': 9, 'photo.stickers': '[sao, mũ]' } },
      { at: 'println("Đang thử: "', say: 'In ra tấm ảnh đang thử.', out: 'Đang thử: 9 [sao, mũ]' },
      { at: 'p.restore(old);', say: 'Bấm hoàn tác. Nam đưa nguyên cái hộp cho tấm ảnh.' },
      { at: 'light = s.light;', to: 's.stickers);', say: 'Ảnh tự mở hộp và chép lại từng thứ.', vars: { 'photo.light': 5, 'photo.stickers': '[sao]' } },
      { at: 'println("Hoàn tác: "', say: 'Mũ đã biến mất, độ sáng về lại 5. Lần này hoàn tác đúng cả hai thứ.', out: 'Hoàn tác: 5 [sao]' },
    ],
  },

  game: {
    plain: 'Hai người ngồi hai máy đấu bóng rổ. Trận thật chạy trên server. Mỗi giây 20 lần, trận đấu tự ghi tỉ số, vị trí bóng… thành một bản chụp, server gửi đi. Máy người chơi cất các bản đó, rồi dựng lại trận để vẽ.',
    bridge: [
      ['Bạn và tấm ảnh (Originator)', '`Photo`', '`MatchSim`: trận đấu. Trận ở server tự chụp mình. Trận dựng ở máy người chơi tự đọc bản chụp'],
      ['Hộp dán kín (Memento)', '`Snapshot`', 'Bản chụp cả trận, viết thành một dãy số dài, gọi là dãy byte'],
      ['Nam giữ hộp (Caretaker)', '`EditHistory`', '`MatchClient`: nằm ở máy người chơi, giữ tối đa 12 bản chụp'],
      ['Lúc nhờ chép ảnh', '`backup(…)`', '**Hơi khác**: `ServerMatch` trên server cứ đều đặn nhờ trận đấu tự chụp, rồi gửi đi'],
      ['Mở hộp, làm ảnh như cũ', '`restore(…)`', '**Hơi khác**: chụp ở server nhưng dựng lại ở máy người chơi'],
    ],
    read: {
      snap: [
        { line: 321, has: 'StreamPeerBuffer.new()', t: 'Lấy một cái hộp trống. Mọi con số sẽ được xếp nối đuôi nhau vào đây.' },
        { line: 322, has: 'put_u32(tick)', t: '`put` là bỏ vào. Số đầu tiên là `tick`: trận đang ở nhịp thứ mấy. `u32` là cỡ của con số, chiếm 4 byte.' },
        { line: 326, has: 'for athlete in athletes', t: 'Đi qua từng vận động viên, nhờ người đó tự ghi phần của mình ở dòng dưới.' },
        { line: 328, has: 'put_u8(ball_mode)', t: 'Từ đây tới dòng 343 là các giá trị còn lại: ai cầm bóng, bóng ở đâu, bay nhanh thế nào. Không cần nhớ từng dòng. Chỉ cần biết chúng luôn được ghi theo đúng thứ tự này.' },
        { line: 344, has: 'return buffer.data_array', t: 'Đóng hộp và trả ra. Giống `return s;` trong `save()` của ví dụ.' },
      ],
      rest: [
        { line: 349, has: 'buffer.data_array = bytes', t: 'Mở đúng cái hộp vừa nhận để đọc.' },
        { line: 350, has: 'tick = buffer.get_u32()', t: '`get` là lấy ra. Lúc ghi, `tick` vào đầu tiên, nên lúc đọc cũng phải lấy `tick` đầu tiên.' },
        { line: 355, has: 'athlete.read(buffer)', t: 'Từng vận động viên tự đọc phần của mình.' },
        { line: 357, has: 'holder = buffer.get_8()', t: '`holder` là người đang cầm bóng. Bằng -1 nghĩa là chưa ai cầm. `get_8` đọc 8 bit, tức 1 byte. Dòng ngay dưới (`shooter`) cũng vậy.' },
      ],
      keep: [
        { line: 103, has: 'func on_snapshot', t: 'Chạy mỗi khi server gửi tới một bản chụp. `bytes` là hộp kín. `tick` là nhãn dán ngoài hộp, cho biết chụp ở nhịp nào.' },
        { line: 104, has: 'lag_ticks > 0', t: 'Ba dòng này chỉ để giả làm mạng chậm khi chơi thử. Bạn bỏ qua được.' },
        { line: 108, has: 'return', t: 'Bản tới muộn, cũ hơn bản đang có: không cất.' },
        { line: 110, has: 'if ack_seq > _acked', t: 'Bốn dòng này đo độ trễ của mạng, không liên quan tới việc cất bản chụp.' },
        { line: 118, has: '_snapshots.pop_front()', t: 'Quá 12 bản thì bỏ bản đứng đầu, tức là bản cũ nhất.' },
      ],
      own: [
        { line: 183, has: 'var own', t: 'Lấy ra nhân vật của chính bạn trong trận vừa dựng lại.' },
        { line: 185, has: '_pending.pop_front()', t: '`_pending` là các thao tác bạn đã bấm mà server chưa trả lời. Cái nào server tính rồi thì bỏ đi.' },
        { line: 187, has: '_latest.predict', t: '`predict` là đoán trước. Máy bạn tự tính luôn các thao tác còn chờ, để bấm phím là nhân vật chạy ngay.' },
        { line: 192, has: 'shown.read(buffer)', t: 'Nhân vật vẽ trên màn hình (`shown`) nhận đúng kết quả vừa đoán.' },
      ],
    },
    good: 'Máy người chơi phải dựng lại cả trận đang chạy ở server. Trận tự gói hàng chục giá trị thành một bản chụp. Phần gửi và cất không mở ra xem, nên thêm giá trị cũng không phải sửa.',
    bad: 'Phần gửi nhận phải tự kể ra hàng chục giá trị để gửi, rồi tự gán lại từng cái. Quên một cái thì hai máy lệch nhau mà không báo lỗi.',
    weak: 'Chỉ là biến thể: bản chụp là dãy byte, không có class riêng. Nó để đồng bộ (các máy thấy cùng một trận), không để hoàn tác. Đọc sai thứ tự đã ghi thì ra số sai, không báo lỗi.',
  },

  start: 'Giống như đang chơi cờ dở thì phải đi ăn cơm. Thứ được ghi lại là…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'mem-v1', text: 'Memento dùng khi cần đưa một object [[quay về]] như lúc trước. Object gốc gọi là Originator, nó [[tự chụp]] mình và tự đọc lại. Bản chụp gọi là [[Memento]]. Nơi cất bản chụp gọi là [[Caretaker]], nơi này [[không mở]] ra xem. Nhờ vậy phần bên trong vẫn để [[private]].', extra: ['public', 'nhiều cách làm'] },
    { id: 'mem-v9', text: 'Em dùng Memento vì máy người chơi phải [[dựng lại cả trận]] đang chạy trên server. Nếu không dùng, phần gửi nhận phải [[kể ra từng giá trị]]. Quên một cái là hai máy [[lệch nhau]]. Với Memento, [[trận đấu tự chụp]] mình. Trận có thêm giá trị thì phần gửi và cất [[giữ nguyên]].', extra: ['hoàn tác cú ném', 'chọn cách chấm điểm'] },
    { id: 'mem-v3', text: 'Trong game, Memento nằm ở trận [[bóng rổ trực tuyến]]. Originator là [[MatchSim]], tức là trận đấu, nó tự chụp và tự đọc lại. Bản chụp là một [[dãy byte]]. Caretaker là [[MatchClient]] ở máy người chơi. Báo cáo ghi biến thể vì bản chụp dùng để [[đồng bộ mạng]], không phải hoàn tác.', extra: ['QuestTracker', 'chấm điểm'] },
    { id: 'mem-v2', text: 'Cả hai đều giúp hoàn tác. Memento cất [[tình trạng]] lúc trước, muốn quay lại thì dùng [[bản chụp]] đó. Command nhớ [[việc đã làm]], muốn quay lại thì [[làm ngược]] việc đó. Em chọn Memento khi việc đó không làm ngược được, như làm mờ ảnh. Đổi lại, nó [[tốn bộ nhớ]] hơn.', extra: ['cách chấm điểm', 'tín hiệu báo tin'] },
  ],
};
