// Lớp dành cho người mới của bài Template Method.
export default {
  short: 'Thứ tự các bước được viết sẵn một lần ở class cha. Class con chỉ điền vài bước còn trống.',

  life: {
    scenes: [
      { h: 'Mỗi lớp một tờ lịch', t: 'Ở phòng gym, lớp chạy bộ và lớp yoga đều điểm danh, khởi động, tập chính, giãn cơ. Chỉ phần tập chính khác nhau. Mỗi lớp chép lịch ra một tờ riêng.' },
      { h: 'Thêm một bước, sót một tờ', t: 'Phòng gym thêm bước trả thẻ ở cuối buổi. Tờ chạy bộ được sửa, tờ yoga bị quên. Tối đó học viên yoga ra về mà chưa được trả thẻ.' },
      { h: 'In một lịch chung', t: 'Giờ chỉ còn một lịch in sẵn thứ tự các bước. Dòng “tập chính” để trống, lớp nào cũng phải điền. Ô “có giãn cơ?” in sẵn “có”, lớp nào muốn thì sửa.' },
    ],
    map: [
      ['Tờ lịch in chung', 'Giữ thứ tự các bước cho mọi lớp', 'AbstractClass (class cha)'],
      ['Thứ tự in trên lịch', 'Làm từ trên xuống, không đảo được', 'template method'],
      ['Dòng “tập chính” để trống', 'Lớp nào cũng phải tự điền', 'Bước abstract'],
      ['Ô “có giãn cơ?” in sẵn “có”', 'Muốn thì sửa, để nguyên cũng được', 'hook'],
      ['Lịch lớp chạy bộ, lịch lớp yoga', 'Đã điền phần riêng của mình', 'ConcreteClass (class con)'],
      ['Huấn luyện viên', 'Nói “bắt đầu”', 'Client'],
    ],
    ask: { q: 'Phòng gym mở thêm lớp boxing. Theo cách dùng lịch in chung, bạn làm gì?', options: [
      { t: 'Chép lịch của lớp chạy bộ ra tờ mới rồi sửa', why: 'Đó là cách cũ. Lần sau thêm một bước, lại phải đi sửa từng tờ.' },
      { t: 'In thêm dòng “đấm bao cát” vào lịch chung', why: 'Lịch chung dùng cho mọi lớp. Làm vậy thì lớp yoga cũng phải đấm bao cát.' },
      { t: 'Lấy lịch chung, điền “đấm bao cát” vào dòng trống', ok: true, why: 'Lịch chung và các lớp cũ giữ nguyên. Đây chính là ý của Template Method.' } ] },
  },

  // Ý chính của `before` và `after`, chép từ hai đoạn đầy đủ bên dưới.
  gist: {
    before: {
      code: `class RunWorkout {
  void start() {
    …  // điểm danh, khởi động, tập, giãn cơ
    System.out.println("Trả thẻ");
  }
}
class YogaWorkout {
  void start() {
    …  // chép lại, chỉ khác bước tập, sót bước cuối
  }
}`,
      hot: ['"Trả thẻ"', 'sót bước cuối'],
      say: 'Hai tờ lịch chép tay gần giống hệt nhau. Thêm bước trả thẻ thì phải sửa từng tờ. Tờ yoga bị quên, máy cũng không báo lỗi.',
    },
    after: {
      code: `abstract class Workout {
  final void start() {  // final: class con không sửa
    checkIn(); warmUp();
    train();
    …  // giãn cơ, nếu lớp đó cần
    returnCard();
  }
  abstract void train();  // dòng để trống
}
class YogaWorkout extends Workout {
  void train() { System.out.println("Giữ tư thế"); }
}`,
      hot: ['start()', 'train()'],
      say: '`Workout` là lịch in chung. Phương thức `start()` giữ thứ tự các bước. `train()` là dòng trống, lớp yoga điền “Giữ tư thế”. Trả thẻ nằm trong lịch chung nên không lớp nào sót.',
    },
    key: 'Thứ tự các bước, còn gọi là khung, viết một lần ở class cha. Class con chỉ điền phần của mình, không đổi được thứ tự.',
  },

  cast: {
    boxes: [
      { story: 'Lịch in chung', does: 'Phương thức `start()` giữ thứ tự, gọi là **template method**. Đến lượt bước nào thì nó gọi bước đó.', role: 'AbstractClass (class cha)' },
      { story: 'Dòng “tập chính”', does: 'Có tên, chưa có nội dung. Lớp nào cũng bắt buộc phải điền.', role: 'Bước abstract' },
      { story: 'Từng lớp tập', does: 'Điền phần riêng của mình: chạy 5 vòng, hoặc giữ tư thế.', role: 'ConcreteClass (class con)' },
    ],
    links: ['để trống', 'dành cho'],
    note: 'Ô “có giãn cơ?” in sẵn “có”. Lớp chạy bộ để nguyên. Lớp yoga tập toàn động tác giãn nên sửa thành “không”. Chỗ tùy chọn như vậy gọi là hook.',
  },

  when: {
    signs: ['Nhiều class làm các bước theo cùng một thứ tự.', 'Chỉ vài bước khác nhau, phần còn lại bị chép đi chép lại.'],
    why: 'Vì phần giống nhau chỉ viết một lần ở class cha. Thêm hay sửa một bước chung thì mọi class con có ngay, không sợ sót.',
    pros: ['Thứ tự nằm một chỗ, dễ đọc và dễ sửa.', 'Class con rất ngắn, chỉ có phần riêng.'],
    cons: ['Class con không đổi được thứ tự.', 'Class con gắn chặt với class cha. Sửa class cha có thể ảnh hưởng mọi class con.'],
    not: 'Mỗi loại có một thứ tự khác hẳn, nên không có gì chung để đưa lên class cha. Cần đổi cách làm lúc đang chạy thì nghĩ tới Strategy.',
  },

  versus: 'strategy',

  before: {
    code: `class RunWorkout {
  void start() {
    System.out.println("Điểm danh");
    System.out.println("Khởi động");
    System.out.println("Chạy 5 vòng");
    System.out.println("Giãn cơ");
    System.out.println("Trả thẻ");
  }
}

class YogaWorkout {
  void start() {
    System.out.println("Điểm danh");
    System.out.println("Khởi động");
    System.out.println("Giữ tư thế");
    System.out.println("Giãn cơ");
  }
}

class Main {
  public static void main(String[] args) {
    RunWorkout run = new RunWorkout();
    run.start();
    YogaWorkout yoga = new YogaWorkout();
    yoga.start();
  }
}`,
    read: [
      { at: 'class RunWorkout', to: '"Trả thẻ"', say: 'Tờ lịch của lớp chạy bộ. Mỗi dòng in ra là một bước. Bước “Trả thẻ” vừa được thêm vào cuối.' },
      { at: 'class YogaWorkout', to: '"Giãn cơ"', say: 'Tờ lịch của lớp yoga, chép từ tờ trên. Chỉ dòng “Giữ tư thế” là của riêng yoga.' },
    ],
    run: [
      { at: 'new RunWorkout()', say: 'Tạo một buổi chạy bộ.', vars: { run: 'buổi chạy bộ' } },
      { at: 'println("Điểm danh")', to: '"Trả thẻ"', say: '`run.start()` làm lần lượt năm bước. Đúng hết.', out: ['Điểm danh', 'Khởi động', 'Chạy 5 vòng', 'Giãn cơ', 'Trả thẻ'] },
      { at: 'new YogaWorkout()', say: 'Tạo một buổi yoga.', vars: { yoga: 'buổi yoga' } },
      { at: 'class YogaWorkout', to: '"Giãn cơ"', say: '`yoga.start()` chạy theo bản chép riêng của nó. Đến “Giãn cơ” là hết.', out: ['Điểm danh', 'Khởi động', 'Giữ tư thế', 'Giãn cơ'] },
      { at: 'println("Trả thẻ")', say: 'Bước trả thẻ chỉ có ở lớp chạy bộ. Yoga bị sót mà máy không báo lỗi. Càng nhiều lớp thì càng dễ sót.' },
    ],
  },

  after: {
    code: `abstract class Workout {
  final void start() {
    checkIn();
    warmUp();
    train();
    if (needsStretch()) stretch();
    returnCard();
  }
  abstract void train();
  boolean needsStretch() { return true; }

  void checkIn() { System.out.println("Điểm danh"); }
  void warmUp() { System.out.println("Khởi động"); }
  void stretch() { System.out.println("Giãn cơ"); }
  void returnCard() { System.out.println("Trả thẻ"); }
}

class RunWorkout extends Workout {
  void train() { System.out.println("Chạy 5 vòng"); }
}
class YogaWorkout extends Workout {
  void train() { System.out.println("Giữ tư thế"); }
  boolean needsStretch() { return false; }
}

class GymApp {
  void open(Workout w) { w.start(); }
}

class Main {
  public static void main(String[] args) {
    GymApp app = new GymApp();
    app.open(new RunWorkout());
    app.open(new YogaWorkout());
  }
}`,
    read: [
      { at: 'abstract class Workout', say: 'Tờ lịch in chung, tức là class cha. `abstract` nghĩa là còn chỗ trống. Vì vậy không thể `new Workout()`, giống như tờ lịch chưa điền thì chưa dùng được.' },
      { at: 'final void start()', to: 'returnCard();', say: 'Thứ tự năm bước, viết đúng một lần. Phương thức giữ thứ tự như thế này gọi là template method. `final` nghĩa là class con không được viết lại nó.' },
      { at: 'abstract void train();', say: 'Dòng để trống. Phương thức này chưa có phần `{ }`, tức là chưa có code. Class con nào không viết `train()` thì máy báo lỗi khi biên dịch.' },
      { at: 'boolean needsStretch() { return true; }', say: 'Ô tùy chọn, gọi là hook. Nó đã có sẵn câu trả lời: `true`, có giãn cơ. Class con muốn khác thì viết lại, không thì thôi.' },
      { at: 'void checkIn()', to: 'void returnCard()', say: 'Bốn bước đã viết sẵn code. Class con nhận sẵn nhờ kế thừa. Riêng `stretch()` có chạy hay không thì tùy câu trả lời của hook.' },
      { at: 'class RunWorkout', to: 'void train()', say: 'Lớp chạy bộ chỉ điền dòng trống. Nó không nhắc gì tới thứ tự.' },
      { at: 'class YogaWorkout', to: 'return false', say: 'Lớp yoga điền dòng trống. Nó còn viết lại hook để trả lời: không cần giãn cơ.' },
      { at: 'class GymApp', to: 'w.start()', say: 'Đây là huấn luyện viên. Nhận buổi tập nào cũng chỉ nói một câu: `start()`.' },
    ],
    run: [
      { at: 'app.open(new RunWorkout())', say: 'Mở một buổi chạy bộ.', vars: { w: 'buổi RunWorkout' } },
      { at: 'final void start()', say: '`w.start()` được gọi. `RunWorkout` không viết `start()`, nên bản ở class cha chạy.' },
      { at: 'checkIn();', to: 'warmUp();', say: 'Hai bước chung đầu tiên.', out: ['Điểm danh', 'Khởi động'] },
      { at: 'train();', say: 'Đến dòng để trống. Class cha gọi `train()`. Bản của ai sẽ chạy?' },
      { at: '"Chạy 5 vòng"', say: 'Object thật là `RunWorkout`, nên bản của nó chạy. Code ở class cha gọi xuống code ở class con.', out: 'Chạy 5 vòng' },
      { at: 'if (needsStretch()) stretch();', say: 'Class cha hỏi: có cần giãn cơ không? `RunWorkout` không viết lại hook, nên câu trả lời là `true`.', out: 'Giãn cơ' },
      { at: 'returnCard();', say: 'Bước cuối.', out: 'Trả thẻ' },
      { at: 'app.open(new YogaWorkout())', say: 'Giờ mở một buổi yoga.', vars: { w: 'buổi YogaWorkout' } },
      { at: 'checkIn();', to: 'warmUp();', say: 'Vẫn là những dòng lúc nãy. Không có bản chép thứ hai.', out: ['Điểm danh', 'Khởi động'] },
      { at: '"Giữ tư thế"', say: 'Đến dòng trống, lần này bản của `YogaWorkout` chạy.', out: 'Giữ tư thế' },
      { at: 'return false', say: 'Class cha lại hỏi hook. Yoga trả lời `false`, nên bước giãn cơ được bỏ qua.' },
      { at: 'returnCard();', say: 'Yoga đã có bước trả thẻ, vì bước này nằm trong lịch chung. Muốn thêm bước nữa thì chỉ sửa `Workout`, lớp nào cũng có.', out: 'Trả thẻ' },
    ],
  },

  game: {
    plain: 'Trong bida, bạn kéo thanh lực rồi thả tay để đánh. Bạn kéo trên bàn để xoay gậy, và chạm vào hình bi cái để chọn điểm xoáy. Chỗ nào cũng theo một thứ tự: nhấn, kéo, thả.',
    bridge: [
      ['Lịch in chung', '`Workout`', '`PoolPointer`: class cha, lo phần nhận chuột và ngón tay. Vùng kéo trên bàn dùng thẳng class này'],
      ['Thứ tự in trên lịch', '`start()`', 'Nhấn, kéo, thả. Đến lúc nào thì class cha gọi bước của lúc đó. **Hơi khác**: mỗi lúc có một phương thức riêng, không gom hết vào một như `start()`'],
      ['Dòng “tập chính” bắt buộc', '`train()`', '**Không có**: bước nào cũng có sẵn mặc định, nên `PoolPointer` không khai báo abstract. Nó vẫn giữ thứ tự và gọi các bước, nên vẫn đúng vai class cha'],
      ['Ô “có giãn cơ?” in sẵn “có”', '`needsStretch()`', 'Năm hook, ví dụ `_pressed()` khi nhấn, `_dragged()` khi kéo'],
      ['Từng lớp tập', '`RunWorkout`, `YogaWorkout`', 'Hai class con: `PoolPowerBar` là thanh lực, `PoolSpinPicker` là ô điểm xoáy'],
    ],
    read: {
      take: [
        { line: 81, has: 'func _take', t: 'Chạy khi người chơi nhấn xuống. `pointer` cho biết ngón tay nào (hay chuột), `at` là chỗ nhấn.' },
        { line: 84, has: 'holder = pointer', t: 'Nhớ ngón tay đang giữ vùng này. Ngón khác chạm vào thì bị bỏ qua.' },
        { line: 86, has: '_pressed(at)', t: 'Đến lượt class con: “vừa có người nhấn, bạn làm phần của bạn đi”.' },
        { line: 92, has: '_dragged(at)', t: 'Tay đang kéo: gọi hook kéo.' },
        { line: 99, has: '_released(at)', t: 'Tay vừa thả: gọi hook thả.' },
      ],
      hooks: [
        { line: 109, has: 'func _accepts', t: 'Hook này trả lời câu hỏi: có nhận cú nhấn không? `-> bool` nghĩa là trả về đúng hoặc sai.' },
        { line: 110, has: 'return true', t: 'Câu trả lời có sẵn: có nhận.' },
        { line: 114, has: 'pass', t: '`pass` nghĩa là không làm gì. Class con không viết lại thì nhấn xuống không có phản ứng riêng.' },
        { line: 125, has: 'func _cancelled', t: 'Dành cho lúc thao tác bị cắt ngang, ví dụ đang kéo thì có cuộc gọi đến.' },
      ],
      bar: [
        { line: 37, has: 'return enabled', t: 'Trả lời class cha: `enabled` là true khi đến lượt người chơi.' },
        { line: 41, has: '_start = at.y', t: 'Nhớ chỗ bắt đầu kéo. `y` là vị trí theo chiều dọc.' },
        { line: 46, has: 'shown = (at.y - _start)', t: 'Lấy quãng đã kéo chia cho quãng kéo dài nhất. Kết quả là lực, từ 0 đến 1.' },
        { line: 53, has: 'shot_asked.emit', t: 'Rung chuông báo “xin đánh”, kèm theo lực.' },
        { line: 57, has: 'shown = 0.0', t: 'Bị cắt ngang thì đưa lực về 0 và không đánh.' },
      ],
      main: [
        { line: 25, has: 'func _main', t: 'Đây là template method: giữ thứ tự từ đầu tới cuối của một lần kiểm thử.' },
        { line: 28, has: 'root.size', t: 'Chuẩn bị: đặt cửa sổ về đúng cỡ chuẩn của game.' },
        { line: 32, has: '_check_errors()', t: 'Xem có lỗi nào bị in ra ngoài dự kiến không.' },
        { line: 33, has: 'print(', t: 'In kết quả: đã kiểm tra bao nhiêu điều, hỏng bao nhiêu.' },
        { line: 34, has: 'quit(', t: 'Thoát. Số 0 nghĩa là đạt, số 1 nghĩa là có lỗi.' },
      ],
    },
    good: 'Phần nhận chuột, ngón tay và thao tác bị cắt ngang chỉ viết một lần ở class cha. Thanh lực và ô điểm xoáy chỉ viết phản ứng của riêng mình.',
    bad: 'Mỗi chỗ phải tự chép phần đó. Sót một chỗ thì cuộc gọi đến giữa lúc kéo có thể thành một cú đánh ngoài ý muốn.',
    weak: 'GDScript, ngôn ngữ của game, không có từ khóa `final` để khóa phương thức. Class con lỡ viết đè lên khung thì máy không báo lỗi. Nhóm giữ khung bằng quy ước và kiểm thử.',
  },

  start: 'Giống như buổi chào cờ đầu tuần ở trường. Thứ tự luôn là…',

  // Bốn câu theo bốn kiểu hỏi: là gì, vì sao dùng, dùng ở đâu, khác pattern nào.
  say: [
    { id: 'tpl-v1', text: 'Template Method dùng khi nhiều class có [[cùng quy trình]], chỉ khác vài bước. [[Class cha]] giữ [[thứ tự các bước]] và gọi từng bước khi đến lượt. [[Class con]] chỉ viết phần riêng. Bước bắt buộc phải viết là bước [[abstract]]. Bước viết hay không cũng được gọi là [[hook]].', extra: ['server', 'chạy nhanh hơn'] },
    { id: 'tpl-v9', text: 'Em dùng Template Method vì các vùng kéo thả của bida có chung thứ tự [[nhấn, kéo, thả]]. Nếu không dùng, mỗi vùng phải [[tự chép]] phần nhận chuột và ngón tay. Sót một chỗ thì cuộc gọi đến có thể thành [[cú đánh ngoài ý muốn]]. Giờ class cha viết phần chung [[một lần]], class con chỉ viết [[phản ứng riêng]].', extra: ['mã trò', 'xóa hết'] },
    { id: 'tpl-v3', text: 'Trong game, Template Method nằm ở thao tác nhấn, kéo, thả của [[màn bida]]. Class cha giữ khung là [[PoolPointer]]. Hai class con là [[PoolPowerBar]] cho thanh lực và [[PoolSpinPicker]] cho ô điểm xoáy. Class con viết lại các [[hook]], ví dụ [[_dragged]] để phản ứng khi kéo.', extra: ['ServerScores', 'QuestTracker'] },
    { id: 'tpl-v2', text: 'Template Method dùng [[kế thừa]]: class cha giữ thứ tự, class con chỉ thay [[vài bước]]. Strategy thì [[giữ một object]] và nhờ nó làm, nên thay [[trọn cách làm]] và đổi được [[lúc chạy]]. Có chung thứ tự thì em chọn Template Method, cần đổi linh hoạt thì em chọn Strategy.', extra: ['một signal', 'số lượng class'] },
  ],
};
