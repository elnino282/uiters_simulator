// Lớp dành cho người mới của bài Mediator.
export default {
  short: 'Nhiều bên cùng làm một việc mà không phải tự nhắc nhau. Ai cũng báo cho một người đứng giữa, người đó bảo từng bên làm gì.',

  life: {
    scenes: [
      { h: 'Bàn đăng ký có ba người', t: 'Khoa mở bàn đăng ký học phần. Nam giữ bảng môn, Linh giữ danh sách lớp, Tú giữ con dấu. Bạn chọn môn, chọn lớp, rồi Tú đóng dấu.' },
      { h: 'Phải tự nhắc nhau', t: 'Bạn đổi môn. Nam phải nhắc Linh thay danh sách, rồi nhắc Tú khoan đóng dấu. Hôm nay Nam quên nhắc Tú. Tú vẫn đóng dấu dù bạn chưa chọn lớp mới.' },
      { h: 'Có thêm trưởng bàn', t: 'Khoa cử Hà làm trưởng bàn. Ai có thay đổi chỉ báo Hà. Hà nhớ quy tắc và bảo từng người làm gì. Bạn đổi môn, Nam báo Hà. Hà bảo Linh và Tú.' },
    ],
    map: [
      ['Hà, trưởng bàn', 'Nghe tin, nhớ quy tắc, bảo từng người làm gì', 'ConcreteMediator'],
      ['Câu báo tin: “Chỗ em vừa đổi”', 'Quy định chung về cách báo tin cho trưởng bàn', 'Mediator (interface)'],
      ['Nam, Linh, Tú', 'Làm việc của mình, không phải nhắc nhau nữa', 'Colleague (nghĩa là đồng nghiệp)'],
    ],
    ask: { q: 'Khoa có quy tắc mới: ai còn nợ học phí thì chưa được đóng dấu. Khi đã có trưởng bàn, quy tắc này nên giao cho ai nhớ?', options: [
      { t: 'Giao cho cả Nam, Linh và Tú', why: 'Đó là cách cũ. Ba người cùng nhớ một quy tắc, chỉ cần một người quên là sai.' },
      { t: 'Giao cho Tú, rồi Tú tự đi hỏi Nam và Linh', why: 'Tú lại phải biết những người khác đang làm gì. Mọi người lại vướng vào nhau như cũ.' },
      { t: 'Giao cho Hà', ok: true, why: 'Mọi quy tắc làm việc chung nằm ở một người. Nam, Linh, Tú vẫn làm như cũ. Đây chính là ý của Mediator.' } ] },
  },

  // Ý chính của `before` và `after`, mỗi bên tối đa 12 dòng, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class SubjectBox {
  ClassList classes;
  void pick(String s) { classes.load(s); }
}
class ClassList {
  RegisterButton button;
  void pick(String id) {
    if (seats > 0) button.enable();
  }
}`,
      hot: ['classes.load(s)', 'button.enable()'],
      say: 'Nam là `SubjectBox` (ô chọn môn), Linh là `ClassList` (danh sách lớp), Tú là `RegisterButton` (nút Đăng ký). Nam gọi Linh, Linh gọi Tú. Đổi môn mà không ai bảo khóa nút.',
    },
    after: {
      code: `class SubjectBox {
  void pick(String s) {
    value = s; form.changed(this);
  }
}
class RegisterForm implements FormMediator {
  public void changed(Object sender) {
    if (sender == subjects) {
      classes.load(subjects.value); button.disable();
    }
  }
}`,
      hot: ['form.changed(this)', 'button.disable()'],
      say: 'Hà là `RegisterForm`. Nam giữ Hà trong biến `form`. `form.changed(this)` nghĩa là báo Hà: “Chỗ em vừa đổi”. Hà xem ai báo, rồi bảo Linh thay danh sách và bảo Tú khóa nút.',
    },
    key: 'Các bên không gọi chéo nhau nữa, chỉ báo tin cho người đứng giữa. Người đó giữ mọi quy tắc và bảo từng bên làm gì.',
  },

  cast: {
    boxes: [
      { story: 'Nam', does: 'Lo bảng môn. Có thay đổi thì báo một câu, không nhắc Linh hay Tú.', role: 'Colleague' },
      { story: 'Hà, trưởng bàn', does: 'Nghe tin, nhớ quy tắc, quyết định ai làm gì tiếp theo.', role: 'ConcreteMediator' },
      { story: 'Linh và Tú', does: 'Nghe Hà rồi làm phần của mình. Linh có thay đổi thì cũng báo Hà.', role: 'Colleague' },
    ],
    links: ['chỉ báo cho', 'giao việc cho'],
    note: 'Colleague nghĩa là đồng nghiệp. `FormMediator` trong code là interface Mediator, quy định cách báo tin. Class cài đặt nó là ConcreteMediator. Chỉ có một người đứng giữa thì có thể bỏ interface này.',
  },

  when: {
    signs: ['Một bên thay đổi thì những bên khác phải làm gì đó, theo quy tắc chung.', 'Các bên gọi chéo nhau. Sửa một quy tắc phải mở nhiều class.'],
    why: 'Vì quy tắc phối hợp được gom về một nơi. Các bên không phải biết nhau, nên sửa hay dùng lại từng bên đều dễ hơn.',
    pros: ['Muốn biết ai làm gì tiếp theo, chỉ cần đọc một class.', 'Kiểm tra riêng được từng bên.'],
    cons: ['Class đứng giữa dễ phình to, vì quy tắc nào cũng dồn vào đó.', 'Số quy tắc không giảm, chỉ được gom về một chỗ.'],
    not: 'Chỉ có hai, ba bên và vài quy tắc ít đổi. Khi đó gọi thẳng nhau dễ đọc hơn. Bàn đăng ký ở bài này nhỏ là để dễ học.',
  },

  versus: 'facade',

  before: {
    code: `class RegisterButton {
  boolean on = false;

  void enable() { on = true; }
  void disable() { on = false; }
}
class ClassList {
  RegisterButton button; String chosen; int seats = 5;

  ClassList(RegisterButton b) { button = b; }
  void load(String subject) {
    chosen = null;
    System.out.println("Hiện lớp của " + subject);
  }
  void pick(String id) {
    chosen = id;
    if (seats > 0) button.enable();
  }
}
class SubjectBox {
  ClassList classes;

  SubjectBox(ClassList c) { classes = c; }
  void pick(String s) { classes.load(s); }
}

class Main {
  public static void main(String[] args) {
    RegisterButton button = new RegisterButton();
    ClassList classes = new ClassList(button);
    SubjectBox subjects = new SubjectBox(classes);
    subjects.pick("SE401");
    classes.pick("SE401.P11");
    System.out.println("Chọn lớp, nút mở: " + button.on);
    subjects.pick("SE100");
    System.out.println("Đổi môn, nút mở: " + button.on);
  }
}`,
    read: [
      { at: 'class RegisterButton {', to: 'void disable()', say: 'Bàn đăng ký giờ là một màn hình. Con dấu của Tú thành nút Đăng ký. `on` là `true` thì nút bấm được, `false` thì nút bị khóa.' },
      { at: 'RegisterButton button; String chosen;', say: 'Danh sách lớp, việc của Linh. Nó giữ cái nút, nhớ lớp đang chọn (`chosen`) và số chỗ còn trống (`seats`). Ví dụ này cho lớp nào cũng còn 5 chỗ.' },
      { at: 'void load(String subject)', to: '}', say: 'Hiện các lớp của môn mới. Danh sách đã thay nên lớp chọn lúc trước bị bỏ: `null` nghĩa là chưa có gì.' },
      { at: 'void pick(String id)', to: 'button.enable()', say: 'Bạn chọn một lớp. Lớp còn chỗ thì danh sách tự tay mở nút. Đây là lúc Linh nhắc Tú.' },
      { at: 'class SubjectBox', to: 'void pick(String s)', say: 'Ô chọn môn, việc của Nam. Đổi môn thì nó gọi danh sách lớp. Nó không hề nhắc tới cái nút.' },
    ],
    run: [
      { at: 'new RegisterButton()', to: 'new SubjectBox(classes)', say: 'Tạo ba thành phần. Danh sách lớp giữ cái nút, ô chọn môn giữ danh sách lớp.', vars: { 'button.on': false, 'classes.chosen': 'null' } },
      { at: 'subjects.pick("SE401")', say: 'Bạn chọn môn SE401. Danh sách hiện các lớp của môn này.', out: 'Hiện lớp của SE401' },
      { at: 'chosen = id;', to: 'button.enable();', say: '`classes.pick("SE401.P11")` chạy vào đây. Danh sách nhớ lớp vừa chọn. Lớp còn chỗ nên nó mở nút.', vars: { 'classes.chosen': '"SE401.P11"', 'button.on': true } },
      { at: 'println("Chọn lớp', say: 'Nút mở. Đúng, vì bạn đã chọn lớp.', out: 'Chọn lớp, nút mở: true' },
      { at: 'subjects.pick("SE100")', say: 'Bạn đổi sang môn SE100. Danh sách thay mới, lớp cũ bị bỏ. Nhưng không ai khóa nút.', vars: { 'classes.chosen': 'null' }, out: 'Hiện lớp của SE100' },
      { at: 'println("Đổi môn', say: 'Nút vẫn mở dù chưa chọn lớp nào. Sai rồi. Quy tắc “đổi môn thì khóa nút” chưa class nào nhớ. Đặt nó vào `ClassList` hay `SubjectBox` đều sửa được. Nhưng quy tắc vẫn nằm rải ở nhiều class, lần sau lại dễ sót.', out: 'Đổi môn, nút mở: true' },
    ],
  },

  after: {
    code: `interface FormMediator { void changed(Object sender); }

class SubjectBox {
  FormMediator form; String value;
  SubjectBox(FormMediator f) { form = f; }
  void pick(String s) { value = s; form.changed(this); }
}
class ClassList {
  FormMediator form; String chosen; int seats = 5;
  ClassList(FormMediator f) { form = f; }
  void load(String subject) {
    chosen = null;
    System.out.println("Hiện lớp của " + subject);
  }
  void pick(String id) { chosen = id; form.changed(this); }
  boolean hasSeat() { return seats > 0; }
}
class RegisterButton {
  boolean on = false;
  void enable() { on = true; }
  void disable() { on = false; }
}
class RegisterForm implements FormMediator {
  SubjectBox subjects = new SubjectBox(this);
  ClassList classes = new ClassList(this);
  RegisterButton button = new RegisterButton();

  public void changed(Object sender) {
    if (sender == subjects) {
      classes.load(subjects.value);
      button.disable();
    }
    if (sender == classes && classes.hasSeat())
      button.enable();
  }
}

class Main {
  public static void main(String[] args) {
    RegisterForm form = new RegisterForm();
    form.subjects.pick("SE401");
    form.classes.pick("SE401.P11");
    System.out.println("Chọn lớp: " + form.button.on);
    form.subjects.pick("SE100");
    System.out.println("Đổi môn: " + form.button.on);
  }
}`,
    read: [
      { at: 'interface FormMediator', say: 'Cách báo tin chung. Người nhận tin phải có phương thức `changed`. `sender` là người gửi. Kiểu `Object` nhận được mọi object, nên thành phần nào gửi cũng được.' },
      { at: 'FormMediator form; String value;', to: 'form = f;', say: 'Ô chọn môn chỉ giữ một thứ bên ngoài: `form`, nơi để báo tin. Hàm tạo nhận nơi đó rồi cất vào biến. Giống như Nam lưu số điện thoại của Hà.' },
      { at: 'void pick(String s)', say: 'Nhớ môn vừa chọn rồi báo tin. `this` là chính object đang chạy dòng này, ở đây là ô chọn môn. Vậy `form.changed(this)` nghĩa là: “Chỗ em vừa đổi, em là ô chọn môn”.' },
      { at: 'class ClassList', to: 'boolean hasSeat()', say: 'Danh sách lớp cũng chỉ báo tin, không còn giữ cái nút. `hasSeat()` trả lời câu hỏi: lớp còn chỗ không?' },
      { at: 'class RegisterForm', say: 'Trưởng bàn Hà. `implements FormMediator` là lời hứa: tôi có phương thức `changed`, cứ báo tin cho tôi.' },
      { at: 'new SubjectBox(this)', to: 'new RegisterButton()', say: 'Trưởng bàn tạo ba thành phần. Chữ `this` ở đây là chính `RegisterForm`. Viết `new SubjectBox(this)` là đưa chính mình cho ô chọn môn giữ: “Có gì thì báo tôi”.' },
      { at: 'public void changed(Object sender) {', to: 'button.enable();', say: 'Mọi quy tắc nằm ở đây. Dấu `==` hỏi: người gửi có đúng là ô chọn môn không? Đúng thì thay danh sách và khóa nút. Nếu là danh sách lớp và còn chỗ thì mở nút.' },
    ],
    run: [
      { at: 'new SubjectBox(this)', to: 'new RegisterButton()', say: '`new RegisterForm()` làm ba dòng này chạy. Hai thành phần đầu nhận được `form` và cất lại.', vars: { 'subjects.form': 'chính form này', 'classes.form': 'chính form này', 'button.on': false } },
      { at: 'void pick(String s)', say: 'Bạn chọn SE401. Ô chọn môn nhớ lại rồi báo cho form.', vars: { 'subjects.value': '"SE401"' } },
      { at: 'if (sender == subjects)', to: 'button.disable();', say: 'Form xem ai gửi: đúng là ô chọn môn. Nó bảo danh sách hiện lớp mới, rồi bảo nút khóa lại.', vars: { 'classes.chosen': 'null' }, out: 'Hiện lớp của SE401' },
      { at: 'void pick(String id)', say: 'Bạn chọn một lớp. Danh sách lớp cũng báo cho form, không gọi nút.', vars: { 'classes.chosen': '"SE401.P11"' } },
      { at: 'if (sender == classes', to: 'button.enable();', say: 'Lần này người gửi là danh sách lớp. Form hỏi còn chỗ không. Còn, nên form bảo nút mở.', vars: { 'button.on': true } },
      { at: 'println("Chọn lớp', say: 'Nút mở. Đúng.', out: 'Chọn lớp: true' },
      { at: 'void pick(String s)', say: 'Bạn đổi sang SE100. Ô chọn môn vẫn chỉ làm một việc: báo cho form.', vars: { 'subjects.value': '"SE100"' } },
      { at: 'if (sender == subjects)', to: 'button.disable();', say: 'Form áp dụng đúng quy tắc lúc nãy: thay danh sách, rồi khóa nút.', vars: { 'classes.chosen': 'null', 'button.on': false }, out: 'Hiện lớp của SE100' },
      { at: 'println("Đổi môn', say: 'Nút đã khóa. Lỗi lúc trước không còn. Ô chọn môn cũng không cần biết là có cái nút.', out: 'Đổi môn: false' },
    ],
  },

  game: {
    plain: 'Bạn đứng cạnh một NPC, tức nhân vật do máy điều khiển, rồi nhấn phím E. Hộp thoại hiện ra, bạn đứng yên, thẻ nhiệm vụ ẩn đi. Nhiều phần phải chạy khớp nhau, nên game có một “trưởng bàn”.',
    bridge: [
      ['Hà, trưởng bàn', '`RegisterForm`', '`GameplayRoot`: nghe tin rồi quyết định bước tiếp theo'],
      ['Nam, Linh, Tú', '`SubjectBox`, `ClassList`, `RegisterButton`', '`InteractionDetector` dò phím E, `QuestTracker` giữ nhiệm vụ, `DialogueRunner` chạy lời thoại…'],
      ['“Chỗ em vừa đổi”', '`form.changed(this)`', 'Phát signal, giống như bấm chuông: “Người chơi vừa nhấn E”. Phần đưa tin này là Observer'],
      ['Cách báo tin chung', 'Interface `FormMediator`', '**Hơi khác**: trong sách, mỗi bên giữ sẵn Mediator để gọi. Ở đây ba class trên chỉ bấm chuông, không biết ai nghe. Vì vậy game không cần interface này'],
      ['Quy tắc Hà nhớ', 'Bên trong `changed()`', 'Nhấn E: hỏi nhiệm vụ có lời thoại riêng không, rồi mở hội thoại. Nói xong: cho đi lại trước, ghi nhận nhiệm vụ sau'],
    ],
    read: {
      wire: [
        { line: 73, has: 'dialogue.line_started.connect', t: '`connect` là đăng ký nghe chuông. Mỗi khi một câu thoại bắt đầu, hàm trong ngoặc sẽ chạy.' },
        { line: 76, has: 'dialogue.finished.connect', t: 'Nói chuyện xong thì `_on_dialogue_finished` chạy.' },
        { line: 77, has: 'dialogue.choice_made.connect', t: '`func` không có tên là một hàm viết ngay tại chỗ. Nó nhớ lại nơi người chơi vừa chọn đi tới, nếu có.' },
        { line: 82, has: 'quest_updated.connect', t: 'Mấy dòng ngay trên lo việc hiện thông báo khi bạn nhận vật phẩm. Còn dòng này: nhiệm vụ sang bước mới thì `_on_quest_updated` chạy.' },
        { line: 84, has: 'modes.mode_changed.connect', t: 'Chế độ đổi, ví dụ từ đi lại sang nói chuyện, thì `_on_mode_changed` chạy.' },
      ],
      request: [
        { line: 184, has: 'func _on_interaction_requested', t: 'Chạy khi người chơi nhấn E. `target` là thứ đang đứng gần, ví dụ một nhân vật.' },
        { line: 186, has: 'return', t: 'Cuộc nói chuyện trước vừa đóng chưa tới 0,3 giây thì bỏ qua lần nhấn này.' },
        { line: 188, has: 'quest_tracker.dialogue_for', t: 'Tìm người sẽ trả lời. Ví dụ An và Huy đứng cùng quầy: bạn bấm vào Huy, nhưng bước này cần An, thì An trả lời. Rồi hỏi `QuestTracker`: “Nhiệm vụ có lời thoại riêng cho người này không?”' },
        { line: 191, has: 'target.current_dialogue()', t: 'Không có (`null`) thì hỏi chính `target` để lấy lời thoại thường ngày.' },
        { line: 200, has: '_talk(lines, subject, target)', t: 'Nếu người trả lời là người cùng quầy thì đổi `target` sang người đó. Xong thì mở cuộc nói chuyện.' },
      ],
      finished: [
        { line: 257, has: 'set_portrait(null)', t: 'Gỡ ảnh chân dung khỏi hộp thoại.' },
        { line: 259, has: 'finish_interaction()', t: 'Báo cho nhân vật kia là đã nói xong, để người đó thôi quay mặt về phía bạn.' },
        { line: 262, has: 'create_timer(REOPEN_DELAY)', t: 'Bắt đầu đếm 0,3 giây. Trong lúc đó nhấn E không mở lại cuộc nói chuyện.' },
        { line: 264, has: '_record(QuestTracker.TALKED_TO', t: 'Ghi lại “đã nói chuyện với người này”. Nhiệm vụ có thể sang bước mới ngay ở dòng này.' },
        { line: 268, has: 'travel_requested.emit', t: 'Chỉ chạy khi người chơi vừa chọn đi tới một chỗ chơi. Phát signal để nơi khác đưa họ tới đó.' },
      ],
      updated: [
        { line: 274, has: 'var done: QuestObjective', t: 'Lấy ra bước nhiệm vụ vừa xong. `A if điều kiện else null` nghĩa là: đúng thì lấy A, sai thì để trống.' },
        { line: 275, has: 'done.leads_on', t: 'Hỏi ba điều. Bước vừa xong có cần người kế tiếp nói ngay không? Người đó có lời thoại không? Người chơi có đang rảnh không?' },
        { line: 277, has: '_talk(quest.objectives[step].dialogue', t: 'Đủ cả ba thì mở luôn cuộc nói chuyện với người kế tiếp.' },
        { line: 279, has: '_follow_up = ', t: 'Việc khác: có bước xong rồi mà nhân vật còn muốn nói thêm. Cất lời đó lại, đợi người chơi rảnh mới nói.' },
      ],
    },
    good: 'Phần dò phím E, phần nhiệm vụ và phần lời thoại không phải gọi nhau. Muốn biết việc gì chạy trước, việc gì chạy sau, em đọc `GameplayRoot`.',
    bad: 'Bộ dò phím E phải tự gọi cả nhiệm vụ lẫn lời thoại. Thứ tự các bước nằm rải ở nhiều file, sửa một chỗ dễ sót chỗ khác.',
    weak: '`GameplayRoot` đã phình to: 348 dòng, mức nhóm tự đặt là khoảng 150. Nó còn giữ một luật chơi, trong khi việc của nó chỉ là phối hợp. Hộp thoại vẫn gọi thẳng `DialogueRunner`, không qua nó.',
  },

  start: 'Lớp mình làm báo tường, có bạn viết bài, bạn vẽ và bạn dán. Thay vì ba bạn tự gọi nhau, …',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'med-v1', text: 'Mediator dùng khi nhiều đối tượng phải phối hợp mà lại [[gọi chéo nhau]]. Ta đặt [[một đối tượng đứng giữa]] để giữ các quy tắc. Mỗi bên có thay đổi thì [[chỉ báo tin]] cho nó. Nó quyết định [[ai làm gì]] tiếp theo. Nhờ vậy các bên [[không cần biết nhau]].', extra: ['kế thừa', 'một bản sao'] },
    { id: 'med-v9', text: 'Em dùng Mediator vì một lần nói chuyện với NPC cần [[nhiều phần phối hợp]] đúng thứ tự. Nếu không dùng, bộ dò phím E phải [[tự gọi]] nhiệm vụ và lời thoại. Các bước sẽ [[nằm rải rác]] ở nhiều file, sửa một chỗ [[dễ sót]] chỗ khác. Gom về GameplayRoot thì em chỉ cần [[đọc một nơi]].', extra: ['chấm điểm', 'một bản lưu'] },
    { id: 'med-v3', text: 'Mediator nằm ở phần [[nói chuyện với NPC]]. Class đứng giữa là [[GameplayRoot]]. Các bên được điều phối gồm [[InteractionDetector]] dò phím E, [[QuestTracker]] giữ nhiệm vụ và [[DialogueRunner]] chạy lời thoại. Chúng báo tin bằng [[signal]]. GameplayRoot nghe rồi quyết định bước tiếp theo.', extra: ['ServerScores', 'chấm điểm piano'] },
    { id: 'med-v2', text: 'Cả hai đều có một class đứng giữa. Facade phục vụ [[người bên ngoài]], cho họ [[một cửa vào]] đơn giản. Các class bên trong [[không báo tin]] về Facade. Mediator thì lo cho [[các thành viên]] trong nhóm. Họ báo tin về, rồi Mediator [[quyết định]] ai làm gì tiếp theo.', extra: ['số lượng class', 'kế thừa'] },
  ],
};
