// Lớp dành cho người mới của bài Strategy. Bài mẫu: tám pattern còn lại theo đúng cấu trúc và giọng văn này.
export default {
  short: 'Một việc có nhiều cách làm. Mỗi cách nằm trong một class riêng, cần cách nào thì gắn cách đó vào.',

  life: {
    scenes: [
      { h: 'Quán có nhiều kiểu giá', t: 'Bạn làm thu ngân. Khách thường trả đủ, thành viên được giảm 10%, giờ vàng giảm nửa giá.' },
      { h: 'Viết hết lên một tờ giấy', t: 'Mọi cách tính nằm chung một tờ dán ở quầy. Thêm giá sinh viên phải gạch xóa, có hôm làm nhòe luôn giá thành viên.' },
      { h: 'Đổi sang thẻ cách tính', t: 'Mỗi cách tính viết trên một tấm thẻ. Quầy có một khe cắm, cắm thẻ nào thì tính theo thẻ đó. Có giá mới thì làm thêm thẻ.' },
    ],
    map: [
      ['Quầy thu ngân', 'Giữ thẻ và tính theo thẻ', 'Context'],
      ['Cỡ thẻ vừa khe cắm', 'Quy định chung để thẻ nào cũng cắm được', 'Strategy (interface)'],
      ['Thẻ thành viên, thẻ giờ vàng', 'Mỗi thẻ là một cách tính', 'ConcreteStrategy'],
      ['Bạn, người cắm thẻ', 'Chọn lúc này dùng thẻ nào', 'Client (trong code là `main`)'],
    ],
    ask: { q: 'Quán muốn thêm giá cho sinh viên. Theo cách dùng thẻ, bạn làm gì?', options: [
      { t: 'Viết thêm một dòng lên tờ giấy ở quầy', why: 'Đó là cách cũ: mọi cách tính chung một chỗ, sửa cái này dễ hỏng cái kia.' },
      { t: 'Làm một tấm thẻ mới rồi cắm vào khe', ok: true, why: 'Quầy và các thẻ cũ giữ nguyên. Đây chính là ý của Strategy.' },
      { t: 'Xây thêm một quầy riêng cho sinh viên', why: 'Tốn công chép lại cả quầy, trong khi chỉ cách tính là khác.' } ] },
  },

  // Ý chính của `before` và `after`, mỗi bên tối đa 12 dòng, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class Order {
  String type; int sum;

  int total() {
    if (type.equals("member")) return sum * 90 / 100;
    if (type.equals("happyHour")) return sum / 2;
    return sum;
  }
}`,
      hot: ['type.equals('],
      say: '`Order` là đơn hàng ở quầy. Mọi cách tính dồn vào `total()`, giống tờ giấy dán ở quầy. Thêm giá mới là phải mở chỗ đó ra sửa.',
    },
    after: {
      code: `class Order {
  private PriceRule rule; int sum;

  void setRule(PriceRule r) { rule = r; }
  int total() { return rule.apply(sum); }
}

class HappyHourPrice implements PriceRule {
  public int apply(int sum) { return sum / 2; }
}`,
      hot: ['rule.apply(sum)'],
      say: '`Order` đóng vai quầy, `rule` là khe cắm, `PriceRule` là cỡ thẻ chung. Quầy nhờ thẻ đang cắm tính giúp. Thêm giá mới là viết thêm một class như `HappyHourPrice`.',
    },
    key: 'Mỗi cách làm nằm trong một class riêng. Muốn đổi cách làm thì đổi thẻ, không sửa quầy.',
  },

  cast: {
    boxes: [
      { story: 'Quầy thu ngân', does: 'Giữ một thẻ và nhờ thẻ tính tiền. Không cần biết đó là thẻ gì.', role: 'Context' },
      { story: 'Cỡ thẻ chung', does: 'Là một interface. Thẻ nào cũng phải trả lời được: “Thu bao nhiêu?”', role: 'Strategy' },
      { story: 'Từng tấm thẻ', does: 'Mỗi thẻ là một cách tính: thẻ thành viên, thẻ giờ vàng.', role: 'ConcreteStrategy' },
    ],
    links: ['chỉ biết', 'được dùng cho'],
    note: 'Người cắm thẻ là bạn. Trong pattern, người chọn cách làm thường là phần code bên ngoài, gọi là Client.',
  },

  when: {
    signs: ['Một việc có nhiều cách làm, và hay có thêm cách mới.', 'Trong code có một chuỗi `if` dài chỉ để chọn cách làm.'],
    why: 'Vì mỗi cách làm nằm riêng một class. Thêm hay sửa một cách thì nơi sử dụng và các cách khác giữ nguyên.',
    pros: ['Đổi cách làm được ngay lúc chương trình đang chạy.', 'Kiểm tra riêng được từng cách.'],
    cons: ['Nhiều class nhỏ hơn.', 'Người chọn phải biết các cách khác nhau chỗ nào.'],
    not: 'Chỉ có hai cách và gần như không đổi. Khi đó một câu `if` là đủ.',
  },

  versus: 'state',

  before: {
    code: `class Order {
  String type; int sum;

  Order(String type, int sum) {
    this.type = type; this.sum = sum;
  }
  int total() {
    if (type.equals("member")) return sum * 90 / 100;
    if (type.equals("happyHour")) return sum / 2;
    return sum;
  }
}

class Main {
  public static void main(String[] args) {
    Order a = new Order("member", 100);
    System.out.println(a.total());
    Order b = new Order("student", 100);
    System.out.println(b.total());
  }
}`,
    read: [
      { at: 'String type; int sum;', say: 'Một đơn hàng nhớ hai thứ: loại khách và tổng tiền (nghìn đồng).' },
      { at: 'int total()', to: 'return sum;', say: 'Tờ giấy dán ở quầy nằm ở đây. Mọi cách tính dồn vào một phương thức, mỗi cách là một câu `if`.' },
    ],
    run: [
      { at: 'new Order("member", 100)', say: 'Tạo đơn 100 nghìn của một thành viên.', vars: { 'a.type': '"member"', 'a.sum': 100 } },
      { at: 'if (type.equals("member"))', say: '`a.total()` chạy vào đây. Loại khách đúng là member nên lấy 90%.' },
      { at: 'println(a.total())', say: 'In ra 90. Đúng.', out: '90' },
      { at: 'new Order("student", 100)', say: 'Khách sinh viên. Nhưng chưa ai viết câu `if` cho student.', vars: { 'b.type': '"student"', 'b.sum': 100 } },
      { at: 'return sum;', say: 'Không câu `if` nào khớp nên rơi xuống dòng cuối, trả nguyên giá.' },
      { at: 'println(b.total())', say: 'In ra 100: sinh viên không được giảm, máy cũng không báo lỗi. Muốn sửa phải mở lại `total()`, nơi đang chứa cả các cách tính đang chạy tốt.', out: '100' },
    ],
  },

  after: {
    code: `interface PriceRule {
  int apply(int sum);
}
class MemberPrice implements PriceRule {
  public int apply(int sum) { return sum * 90 / 100; }
}
class HappyHourPrice implements PriceRule {
  public int apply(int sum) { return sum / 2; }
}

class Order {
  private PriceRule rule; int sum;

  Order(PriceRule rule, int sum) {
    this.rule = rule; this.sum = sum;
  }
  void setRule(PriceRule r) { rule = r; }
  int total() { return rule.apply(sum); }
}

class Main {
  public static void main(String[] args) {
    Order a = new Order(new MemberPrice(), 100);
    System.out.println(a.total());  // lần 1
    a.setRule(new HappyHourPrice());
    System.out.println(a.total());  // lần 2
  }
}`,
    read: [
      { at: 'interface PriceRule {', to: '}', say: 'Cỡ thẻ chung. Ai muốn làm “cách tính tiền” thì phải có phương thức `apply`: đưa vào tổng tiền, trả ra số phải thu.' },
      { at: 'class MemberPrice', to: '}', say: 'Tấm thẻ thứ nhất, chỉ chứa cách tính của thành viên. `implements` nghĩa là “tôi theo đúng cỡ thẻ `PriceRule`”.' },
      { at: 'class HappyHourPrice', to: '}', say: 'Tấm thẻ thứ hai. Nó không biết gì về tấm thứ nhất.' },
      { at: 'PriceRule rule; int sum;', say: 'Khe cắm thẻ của quầy. Biến `rule` nhận bất kỳ tấm thẻ nào, miễn là đúng cỡ `PriceRule`.' },
      { at: 'void setRule', say: 'Rút thẻ cũ, cắm thẻ mới.' },
      { at: 'int total()', say: 'Dòng quan trọng nhất. Đơn hàng không tự tính nữa mà nhờ tấm thẻ đang cắm tính giúp. Không còn câu `if` nào.' },
    ],
    run: [
      { at: 'new Order(new MemberPrice(), 100)', say: 'Tạo đơn 100 nghìn và cắm sẵn thẻ thành viên.', vars: { 'a.rule': 'thẻ MemberPrice', 'a.sum': 100 } },
      { at: 'int total()', say: '`a.total()` gọi `rule.apply(100)`. Thẻ đang cắm là gì?' },
      { at: 'return sum * 90 / 100', say: 'Là `MemberPrice`, nên dòng này chạy: 100 × 90 / 100 = 90.' },
      { at: '// lần 1', say: 'In ra 90.', out: '90' },
      { at: 'a.setRule(new HappyHourPrice())', say: 'Đến giờ vàng. Vẫn đơn hàng đó, chỉ thay thẻ.', vars: { 'a.rule': 'thẻ HappyHourPrice' } },
      { at: 'int total()', say: 'Vẫn đúng dòng code lúc nãy, không sửa chữ nào.' },
      { at: 'return sum / 2', say: 'Nhưng lần này thẻ giờ vàng chạy: 100 / 2 = 50. Cùng một lời gọi, class khác chạy: đó là đa hình.' },
      { at: '// lần 2', say: 'In ra 50. Muốn thêm giá sinh viên thì viết thêm một class, `Order` giữ nguyên.', out: '50' },
    ],
  },

  game: {
    plain: 'Chơi xong một minigame, máy chủ (server) phải chấm điểm. Ném bóng, piano, bida chấm khác nhau. Mỗi trò có một “thẻ luật chấm” riêng, máy chủ lấy đúng thẻ của trò đó ra dùng.',
    bridge: [
      ['Quầy thu ngân', '`Order`', '`ServerScores` (Context): nơi chấm điểm'],
      ['Cỡ thẻ chung', '`PriceRule`', '`ScoreGame` (Strategy): class cha, làm kiểu chung cho mọi luật chấm. Game viết bằng GDScript, ngôn ngữ này không có interface'],
      ['Một tấm thẻ', '`MemberPrice`', '`ShootoutScoreGame` cho Ném bóng, `PianoScoreGame` cho piano… (ConcreteStrategy)'],
      ['Cắm thẻ', '`setRule(…)`', '**Hơi khác**: không cắm từng thẻ. Mọi thẻ để sẵn trong bảng tra `games`, đưa mã trò vào là lấy ra đúng thẻ'],
    ],
    read: {
      register: [
        { line: 90, has: 'for game: ScoreGame in', t: 'Tạo sẵn mỗi trò một thẻ luật, rồi đi qua từng thẻ. `.new()` giống `new …()` của Java.' },
        { line: 92, has: 'games[game.game_id()] = game', t: 'Cất thẻ vào từ điển `games`, khóa là mã trò. Sau này đưa mã trò là lấy được thẻ.' },
      ],
      base: [
        { line: 43, has: 'func recount', t: '`func` là phương thức. Tên này nghĩa là “đếm lại”.' },
        { line: 44, has: 'return summary', t: 'Mặc định: trả lại y nguyên bản tóm tắt mà máy người chơi gửi lên.' },
        { line: 47, has: 'func score', t: 'Mặc định mọi trò được 0 điểm. Trò nào cần thì viết lại phương thức này.' },
      ],
      pool: [
        { line: 28, has: 'return true', t: 'Bida: bên ít điểm hơn vẫn có thể thắng, vì đánh bi số 8 vào lỗ quá sớm là thua ngay. Do đó bên nào thắng cũng chấp nhận.' },
        { line: 36, has: 'if winner < 0', t: 'Không có ai thắng thì ván này không hợp lệ.' },
      ],
    },
    good: 'Thêm trò mới thì viết thêm một class luật rồi đăng ký, tức là đưa nó vào bảng tra `games`. Phần kiểm tra chung và lưu điểm dùng lại.',
    bad: 'Mọi luật dồn vào một file với rất nhiều nhánh `if` theo tên trò. Sửa luật bida có thể làm hỏng piano.',
    weak: 'Thêm trò mới vẫn phải sửa một chỗ trong `ServerScores` để đăng ký. Ở đó cũng còn vài câu `if` riêng cho trò Lớp học và piano.',
  },

  start: 'Giống như máy ảnh có nhiều chế độ chụp. Phần không đổi là…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'str-v1', text: 'Strategy dùng khi [[một việc]] có [[nhiều cách làm]]. Mỗi cách được đặt vào [[một class riêng]], tất cả theo chung [[một interface]]. Context giữ một cách làm và [[nhờ nó làm giúp]], nên đổi cách làm được ngay [[lúc chạy]].', extra: ['một câu if', 'lúc biên dịch'] },
    { id: 'str-v9', text: 'Em dùng Strategy vì mỗi minigame [[chấm điểm một kiểu]]. Nếu không dùng, một file sẽ có [[rất nhiều nhánh if]] theo tên trò, sửa luật bida [[dễ làm hỏng]] luật piano. Khi mỗi luật là [[một class riêng]], thêm trò mới em chỉ [[viết thêm class]] và đăng ký nó.', extra: ['một signal', 'xóa trò cũ'] },
    { id: 'str-v3', text: 'Trong game, Strategy nằm ở phần [[server chấm điểm]] minigame. Context là [[ServerScores]]. Kiểu chung là [[ScoreGame]]. Các luật cụ thể là [[ShootoutScoreGame]] cho Ném bóng và [[PianoScoreGame]] cho piano.', extra: ['ModeController', 'QuestTracker'] },
    { id: 'str-v2', text: 'Hai pattern có hình vẽ giống nhau nhưng khác [[mục đích]]. Với Strategy, [[bên ngoài chọn]] cách làm, và các cách làm [[không biết nhau]]. Với State, object [[chuyển trạng thái]] theo luật: đang ở trạng thái này thì [[được sang]] trạng thái kia.', extra: ['số lượng class', 'kế thừa'] },
  ],
};
