// Lớp dành cho người mới của bài Facade.
export default {
  short: 'Đặt một class đứng trước nhiều class khác. Bên ngoài chỉ nói một câu, class đó lo gọi những class còn lại.',

  life: {
    scenes: [
      { h: 'Đăng ký phải đi bốn phòng', t: 'Muốn học thêm một lớp, bạn phải tự đi bốn phòng: học phí, giữ chỗ, thời khóa biểu, rồi phòng thư để có email xác nhận. Đi sai thứ tự là phải quay lại.' },
      { h: 'Người nhớ, người quên', t: 'Bạn của bạn đi đủ. Còn bạn quên phòng thư nên không có email, cũng không ai nhắc. Trường đổi thứ tự thì ai cũng phải học lại đường.' },
      { h: 'Trường mở một quầy đăng ký', t: 'Bạn chỉ nói một câu: “Em đăng ký lớp này”. Quầy gọi bốn phòng, đúng thứ tự. Giáo vụ cần thêm chỗ cho lớp thì vẫn vào thẳng phòng giữ chỗ.' },
    ],
    map: [
      ['Bạn, người đến đăng ký', 'Nói mình muốn gì', 'Client'],
      ['Quầy đăng ký', 'Biết phải gọi phòng nào trước, phòng nào sau', 'Facade'],
      ['Bốn phòng phía sau', 'Mỗi phòng làm một việc thật', 'Subsystem (hệ con)'],
      ['Giáo vụ', 'Cần việc quầy không nhận, nên vào thẳng phòng', 'Client gọi thẳng hệ con'],
    ],
    ask: { q: 'Phòng giữ chỗ chuyển sang tòa nhà khác. Để sinh viên vẫn đăng ký được, ai cần biết đường mới?', options: [
      { t: 'Mọi sinh viên muốn đăng ký', why: 'Đó là lúc chưa có quầy: ai cũng phải tự đi nên ai cũng phải thuộc đường.' },
      { t: 'Ba phòng còn lại', why: 'Các phòng chỉ làm việc của mình. Việc đi từ phòng này sang phòng kia là của quầy.' },
      { t: 'Chỉ người ở quầy đăng ký', ok: true, why: 'Sinh viên vẫn nói đúng một câu như cũ. Đây chính là ý của Facade.' } ] },
  },

  // Ý chính của `before` và `after`, mỗi bên tối đa 12 dòng, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class WebPage {
  …
  void onRegister() {
    if (tuition.owes("Lan")) return; // nợ học phí
    seats.hold("Lan", "SE104");      // giữ chỗ
    timetable.add("Lan", "SE104");   // ghi lịch
    // quên mail.confirm(…), máy không báo lỗi
  }
}`,
      hot: ['seats.hold(', 'timetable.add(', '// quên'],
      say: 'Trang web đi từng phòng thay sinh viên, và đã quên phòng thư (`mail`). App điện thoại cũng phải chép lại các dòng này. Ai chép thiếu thì sinh viên mất email.',
    },
    after: {
      code: `class WebPage {
  void onRegister() { office.enroll("Lan", "SE104"); }
}
class EnrollFacade {
  boolean enroll(String sv, String lop) {
    if (tuition.owes(sv)) return false;
    seats.hold(sv, lop);
    timetable.add(sv, lop);
    mail.confirm(sv, lop);
    return true;
  }
}`,
      hot: ['office.enroll(', 'boolean enroll('],
      say: '`office` là quầy đăng ký. Trang web chỉ nói một câu: “đăng ký giúp” (`enroll`). Quầy gọi đủ bốn phòng, đúng thứ tự, nên không ai còn quên email.',
    },
    key: 'Bên ngoài chỉ nói mình muốn gì. Một class đứng trước lo gọi các class phía sau, đúng thứ tự.',
  },

  cast: {
    boxes: [
      { story: 'Sinh viên', does: 'Chỉ nói mình muốn gì: “Em đăng ký lớp này”. Trong code là trang web.', role: 'Client (bên gọi)' },
      { story: 'Quầy đăng ký', does: 'Nhớ phải gọi phòng nào, theo thứ tự nào. Không làm thay các phòng.', role: 'Facade' },
      { story: 'Bốn phòng phía sau', does: 'Mỗi phòng làm một việc thật. Có người gọi thì làm, không cần biết có quầy.', role: 'Subsystem (hệ con)' },
    ],
    links: ['nói một câu với', 'giao việc cho'],
    note: 'Quầy không khóa lối cũ. Giáo vụ cần một việc quầy không nhận thì vẫn vào thẳng phòng giữ chỗ.',
  },

  when: {
    signs: ['Muốn xong một việc phải gọi nhiều class, thường phải đúng thứ tự.', 'Nhiều nơi trong code chép lại cùng một chuỗi lời gọi đó.'],
    why: 'Vì bên ngoài có một giao diện đơn giản, tức là ít thứ phải gọi và dễ gọi. Thứ tự các bước chỉ nằm ở một chỗ nên khó quên bước. Phía sau thay đổi thì thường chỉ sửa Facade.',
    pros: ['Nơi gọi chỉ cần biết một class.', 'Cần việc đặc biệt thì vẫn gọi thẳng class phía sau được.'],
    cons: ['Có thêm một class đứng giữa phải viết và sửa.', 'Cứ nhét thêm việc vào thì Facade phình to, ôm quá nhiều việc.'],
    not: 'Phía sau chỉ có một hai class và chúng vốn đã dễ gọi.',
  },

  versus: 'mediator',

  before: {
    code: `class Tuition {
  boolean owes(String sv) { return sv.equals("Bình"); }
}
class Seats {
  void hold(String sv, String lop) {
    System.out.println("Giữ chỗ cho " + sv);
  }
}
class Timetable {
  void add(String sv, String lop) {
    System.out.println("Ghi lịch cho " + sv);
  }
}
class Mail {
  void confirm(String sv, String lop) {
    System.out.println("Gửi email cho " + sv);
  }
}

class MobileApp {
  Tuition tuition = new Tuition(); Mail mail = new Mail();
  Seats seats = new Seats();
  Timetable timetable = new Timetable();
  void onRegister() {
    if (tuition.owes("An")) return;
    seats.hold("An", "SE104");
    timetable.add("An", "SE104");
    mail.confirm("An", "SE104");
  }
}
class WebPage {
  Tuition tuition = new Tuition();
  Seats seats = new Seats();
  Timetable timetable = new Timetable();
  void onRegister() {
    if (tuition.owes("Lan")) return;
    seats.hold("Lan", "SE104");
    timetable.add("Lan", "SE104");
  }
}

class Main {
  public static void main(String[] args) {
    new MobileApp().onRegister();
    new WebPage().onRegister();
  }
}`,
    read: [
      { at: 'class Tuition', to: 'Gửi email', say: 'Bốn phòng. `Tuition` lo học phí, `Seats` giữ chỗ, `Timetable` ghi lịch, `Mail` gửi email. `sv` là tên sinh viên, `lop` là mã lớp. `equals` hỏi hai chuỗi có giống nhau không, nên ở đây chỉ Bình còn nợ.' },
      { at: 'class MobileApp', to: 'mail.confirm("An"', say: 'App điện thoại. `onRegister()` chạy khi có người bấm nút “Đăng ký”. App phải tự giữ cả bốn phòng và tự gọi đúng thứ tự.' },
      { at: 'class WebPage', to: 'timetable.add("Lan"', say: 'Trang web cũng cần đăng ký, nên các dòng đó bị chép lại. So hai class xem trang web thiếu gì.' },
    ],
    run: [
      { at: 'new MobileApp().onRegister()', say: 'An bấm “Đăng ký” trên app.' },
      { at: 'if (tuition.owes("An"))', say: 'Hỏi phòng học phí: An có nợ không? Trong ví dụ này chỉ Bình nợ, nên máy đi tiếp.' },
      { at: 'seats.hold("An"', say: 'Gọi phòng giữ chỗ.', out: 'Giữ chỗ cho An' },
      { at: 'timetable.add("An"', say: 'Gọi phòng thời khóa biểu.', out: 'Ghi lịch cho An' },
      { at: 'mail.confirm("An"', say: 'Gọi phòng thư. An xong đủ bốn việc.', out: 'Gửi email cho An' },
      { at: 'new WebPage().onRegister()', say: 'Đến lượt Lan bấm “Đăng ký” trên trang web. Lan cũng không nợ học phí.' },
      { at: 'seats.hold("Lan"', say: 'Giữ chỗ cho Lan. Vẫn ổn.', out: 'Giữ chỗ cho Lan' },
      { at: 'timetable.add("Lan"', say: 'Ghi lịch xong là hết. Người viết trang web đã quên dòng gửi email. Lan không nhận được gì, máy cũng không báo lỗi.', out: 'Ghi lịch cho Lan' },
    ],
  },

  after: {
    code: `class Tuition {
  boolean owes(String sv) { return sv.equals("Bình"); }
}
class Seats {
  void hold(String sv, String lop) {
    System.out.println("Giữ chỗ cho " + sv);
  }
  void grow(String lop, int n) {
    System.out.println(lop + " thêm " + n + " chỗ");
  }
}
class Timetable {
  void add(String sv, String lop) {
    System.out.println("Ghi lịch cho " + sv);
  }
}
class Mail {
  void confirm(String sv, String lop) {
    System.out.println("Gửi email cho " + sv);
  }
}

class EnrollFacade {
  Tuition tuition = new Tuition(); Mail mail = new Mail();
  Seats seats = new Seats();
  Timetable timetable = new Timetable();
  boolean enroll(String sv, String lop) {
    if (tuition.owes(sv)) return false;
    seats.hold(sv, lop);
    timetable.add(sv, lop);
    mail.confirm(sv, lop);
    return true;
  }
}
class WebPage {
  EnrollFacade office = new EnrollFacade();
  void onRegister() { office.enroll("Lan", "SE104"); }
}
class AdminTool {
  Seats seats = new Seats();
  void addSeats() { seats.grow("SE104", 10); }
}
class Main {
  public static void main(String[] args) {
    new WebPage().onRegister();
    new AdminTool().addSeats();
  }
}`,
    read: [
      { at: 'class Tuition', to: 'Gửi email', say: 'Vẫn bốn phòng cũ. Các việc cũ giữ nguyên từng chữ. Không phòng nào nhắc tới `EnrollFacade`: chúng không biết có quầy.' },
      { at: 'void grow', to: 'thêm', say: 'Một việc phòng giữ chỗ làm được: thêm chỗ cho lớp. Sinh viên không cần việc này, lát nữa giáo vụ sẽ cần.' },
      { at: 'class EnrollFacade', to: 'Timetable timetable', say: 'Quầy đăng ký. Quầy giữ cả bốn phòng, để lúc cần thì gọi. Đây là quan hệ “có một” (HAS-A) bạn đã học.' },
      { at: 'boolean enroll', to: 'return true', say: 'Phần quan trọng nhất. Bốn lời gọi và thứ tự của chúng giờ nằm ở một chỗ. Quầy không tự làm, nó giao từng việc cho đúng phòng.' },
      { at: 'class WebPage', to: 'office.enroll', say: 'Trang web chỉ còn biết quầy, qua biến `office`. Bấm nút thì nói một câu: `enroll`, nghĩa là “đăng ký giúp”.' },
      { at: 'class AdminTool', to: 'seats.grow', say: 'Công cụ của giáo vụ. Quầy không có việc “thêm chỗ”, nên nó gọi thẳng phòng giữ chỗ. Cách này được phép.' },
    ],
    run: [
      { at: 'new WebPage().onRegister()', say: 'Lan bấm “Đăng ký” trên trang web, giống lần trước.' },
      { at: 'office.enroll("Lan", "SE104")', say: 'Trang web nói đúng một câu với quầy. Phần còn lại không phải việc của nó.' },
      { at: 'if (tuition.owes(sv))', say: 'Máy nhảy vào quầy. Quầy hỏi học phí trước. Lan không nợ nên đi tiếp.', vars: { sv: '"Lan"', lop: '"SE104"' } },
      { at: 'seats.hold(sv, lop)', say: 'Quầy gọi phòng giữ chỗ.', out: 'Giữ chỗ cho Lan' },
      { at: 'timetable.add(sv, lop)', say: 'Quầy gọi phòng thời khóa biểu.', out: 'Ghi lịch cho Lan' },
      { at: 'mail.confirm(sv, lop)', say: 'Lần này Lan có email. App điện thoại gọi `enroll` cũng sẽ có đủ. Không ai còn phải nhớ dòng này nữa, trừ quầy.', out: 'Gửi email cho Lan' },
      { at: 'return true', say: 'Quầy báo lại: đăng ký xong.' },
      { at: 'new AdminTool().addSeats()', say: 'Giáo vụ gọi thẳng `Seats`, không qua quầy, và vẫn chạy. Facade thêm một lối đi dễ, không khóa lối cũ.', vars: { sv: null, lop: null }, out: 'SE104 thêm 10 chỗ' },
    ],
  },

  game: {
    plain: 'Máy chủ có bốn bộ phận quản lý trận: bóng rổ, cầu lông, bida, phòng chờ chung. Có người rời phòng, máy chủ chỉ báo một “quầy”. Quầy báo cả bốn, khỏi tìm xem người đó ở trận nào. Bên nào đang có người đó thì xử lý.',
    bridge: [
      ['Sinh viên', '`WebPage`', '`NetServer`, phần chính của máy chủ. Đây là Client.'],
      ['Quầy đăng ký', '`EnrollFacade`', '`ServerMatchHub`, gọi tắt là hub. Đây là Facade.'],
      ['Nói một câu: “Em đăng ký lớp này”', '`enroll(…)`', '`peer_left(…)`: báo “người này vừa rời phòng”'],
      ['Bốn phòng phía sau', '`Tuition`, `Seats`, `Timetable`, `Mail`', 'Bốn bộ phận (hệ con): `ServerMatches` (bóng rổ), `ServerBadmintonMatches` (cầu lông), `ServerPoolMatches` (bida), `ServerMatchLobbies` (phòng chờ chung, nơi hẹn đấu với người ở phòng khác)'],
      ['Giáo vụ vào thẳng một phòng', '`AdminTool` gọi `grow(…)`', '`NetServer` vẫn nối thẳng tới từng bộ phận để biết khi nào một trận vừa được lưu kết quả'],
    ],
    read: {
      init: [
        { line: 31, has: 'func _init', t: '`_init` là hàm tạo trong GDScript. Những thứ trong ngoặc được đưa vào để bốn bộ phận dùng chung.' },
        { line: 33, has: 'basketball = ServerMatches.new', t: 'Tạo bộ phận bóng rổ rồi giữ trong biến `basketball`. Giống quầy giữ một phòng.' },
        { line: 34, has: 'badminton = ServerBadmintonMatches.new', t: 'Tạo bộ phận cầu lông.' },
        { line: 38, has: 'pool = ServerPoolMatches.new', t: 'Tạo bộ phận bida (tiếng Anh là pool).' },
        { line: 42, has: 'lobbies = ServerMatchLobbies.new', t: 'Tạo bộ phận phòng chờ chung. Vậy là đủ bốn.' },
      ],
      peerLeft: [
        { line: 200, has: 'func peer_left', t: 'Một câu duy nhất cho bên ngoài: “người này đã rời phòng”. `peer_id` là mã của người đó. `dropped` là `true` nếu bị mất kết nối, là `false` nếu tự rời.' },
        { line: 202, has: 'lobbies.peer_left', t: 'Báo phòng chờ chung, có kèm lý do rời.' },
        { line: 203, has: 'basketball.peer_left', t: 'Báo bóng rổ. Bộ phận này không nhận lý do rời.' },
        { line: 204, has: 'badminton.peer_left', t: 'Báo cầu lông, có kèm lý do.' },
        { line: 206, has: 'pool.peer_left', t: 'Bida khi bị mất kết nối: gọi `peer_left`.' },
      ],
      place: [
        { line: 64, has: 'var marker', t: 'Tìm điểm đặt theo tên. `marker` là một điểm đánh dấu sẵn trong màn.' },
        { line: 69, has: 'bench_seats.stand()', t: 'Màn có ghế thì cho nhân vật đứng dậy trước.' },
        { line: 70, has: 'player.global_position', t: 'Đặt nhân vật vào đúng điểm đó.' },
        { line: 72, has: 'player.velocity', t: 'Cho nhân vật đứng yên: vận tốc bằng 0.' },
        { line: 75, has: 'motion_updated.emit', t: 'Phát signal báo hướng, để nhân vật quay mặt đúng phía.' },
      ],
    },
    good: 'Có người rời phòng thì `NetServer` chỉ gọi một dòng. Hub báo đủ cả bốn bộ phận. Cái lợi chính ở đây là không sót bên nào.',
    bad: '`NetServer` phải tự gọi cả bốn bộ phận ở nhiều chỗ: lúc có người vào, lúc có người rời, lúc đếm số trận. Sót một bộ phận thì người đã đi vẫn còn giữ chỗ trong trận.',
    weak: '`NetServer` có chỗ vẫn nối thẳng tới từng bộ phận. Các bộ phận còn hỏi nhau qua hub, nên hub có thêm vai Mediator. Nhưng `NetServer` gọi hub để khỏi gọi từng bộ phận. Từ phía đó, hub là Facade.',
  },

  start: 'Giống như đặt một chuyến du lịch trọn gói. Phía sau, công ty phải…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'fac-v1', text: 'Facade dùng khi một việc cần [[nhiều class]] phối hợp [[đúng thứ tự]]. Ta đặt phía trước một class có [[giao diện đơn giản]]. Client gọi một phương thức, Facade [[giao việc]] xuống từng class phía sau. Các class đó [[không biết]] có Facade. Khi cần, Client vẫn [[gọi thẳng]] chúng được.', extra: ['kế thừa', 'một câu if'] },
    { id: 'fac-v9', text: 'Em dùng Facade vì khi có người rời phòng, phải báo cho [[cả bốn bộ phận]] quản lý trận. Nếu không dùng, NetServer phải [[tự gọi từng bộ phận]] ở nhiều chỗ. Chỉ cần [[sót một bộ phận]] là người đã đi vẫn [[giữ chỗ]] trong trận. Có ServerMatchHub đứng trước, NetServer [[chỉ gọi một dòng]] là đủ.', extra: ['một câu hỏi', 'đổi luật chơi'] },
    { id: 'fac-v3', text: 'Trong game, Facade nằm ở phần quản lý [[trận đấu trực tuyến]] trên server. Facade là [[ServerMatchHub]], gọi tắt là hub. ServerMatches lo [[bóng rổ]], ServerBadmintonMatches lo [[cầu lông]]. Hai bộ phận nữa lo bida và phòng chờ chung. Client là [[NetServer]]: nó gọi hub một dòng, hub chia việc xuống cả bốn.', extra: ['QuestTracker', 'chấm điểm'] },
    { id: 'fac-v10', text: 'Cả hai đều có một class [[đứng giữa]] nhiều class khác. Với Facade, lời gọi đi [[một chiều]] từ ngoài vào, để bên ngoài [[dễ gọi hơn]]. Với Mediator, các class bên trong [[báo ngược lại]] cho class đứng giữa. Nó bảo class khác làm tiếp, nhờ vậy chúng [[phối hợp với nhau]].', extra: ['kế thừa', 'số lượng class'] },
  ],
};
