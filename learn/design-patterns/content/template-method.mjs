const V = 'game/scripts/minigames/pool/view/';
const T = 'game/tests/support/';

// Cách nói chỉ đúng với một bên, dùng cho câu so sánh với Strategy và câu hỏi tiếp của nó.
const SIDES = [
  { name: ['template method', 'template'], says: ['kế thừa', 'inheritance', 'extends', 'is-a', 'class cha', 'lớp cha', 'class con', 'lớp con', 'subclass', 'vài bước', 'một số bước', 'mấy bước', 'vài chỗ', 'mấy chỗ', 'chỗ trống', 'dòng trống', 'giữ thứ tự', 'chung thứ tự', 'cùng thứ tự', 'thứ tự cố định', 'giữ khung', 'bộ khung', 'hook', 'in sẵn', 'in chung', 'lịch chung', 'lớp yoga', 'là cố định', 'thì cố định', 'cố định luôn', 'không đổi được', 'không thay được', 'không đổi sang'] },
  { name: ['strategy'], says: ['composition', 'has-a', 'giữ một object', 'giữ object', 'giữ một đối tượng', 'giữ đối tượng', 'cầm một object', 'cầm object', 'cắm', 'gắn object', 'nhờ nó làm', 'nhờ object', 'ủy quyền', 'trọn cách làm', 'cả cách làm', 'nguyên cách làm', 'trọn thuật toán', 'cả thuật toán', 'toàn bộ thuật toán', 'trọn gói', 'thay trọn', 'đổi được + chạy', 'đổi lúc chạy', 'thay được + chạy', 'thay lúc chạy', 'đổi được giữa', 'lúc nào cũng được', 'đổi linh hoạt', 'đổi qua lại', 'xe buýt', 'xe máy', 'kẹt xe', 'cách đi học', 'trọn chuyến đi', 'cả chuyến đi'] },
];

export default {
  id: 'template-method',
  name: 'Template Method',
  group: 'Behavioral',
  level: 'Đã áp dụng',
  report: '7.2.3',
  where: 'Thao tác nhấn, kéo, thả trong bida',
  allow: ['power_changed', 'spin_changed', 'held_at', 'final', 'abstract', '_relased'],
  one: 'Class cha giữ khung và thứ tự của một thuật toán, class con chỉ điền nội dung cho vài bước.',
  ask: 'Quy trình giống nhau, chỉ vài bước khác nhau. Ai giữ thứ tự các bước?',

  snippets: {
    gui: { file: V + 'pool_pointer.gd', start: 45, end: 59, has: 'func _gui_input', title: 'PoolPointer._gui_input(): phần cảm ứng' },
    take: { file: V + 'pool_pointer.gd', start: 81, end: 100, has: 'func _take', title: 'PoolPointer: khung nhấn, kéo, thả' },
    cancel: { file: V + 'pool_pointer.gd', start: 36, end: 42, has: 'Lets the pointer go without acting', title: 'PoolPointer.cancel(): buông mà không hành động' },
    hooks: { file: V + 'pool_pointer.gd', start: 108, end: 126, has: 'Whether a press at', title: 'PoolPointer: năm hook có thân mặc định' },
    bar: { file: V + 'pool_power_bar.gd', start: 36, end: 57, has: 'func _accepts', title: 'PoolPowerBar: ghi đè cả năm hook' },
    spin: { file: V + 'pool_spin_picker.gd', start: 30, end: 51, has: 'func _accepts', title: 'PoolSpinPicker: chỉ ghi đè ba hook' },
    screen: { file: V + 'pool_screen.gd', start: 173, end: 184, has: 'aim_pad.pointer_pressed.connect', title: 'PoolScreen._ready(): nối signal của vùng ngắm và thanh lực' },
    main: { file: T + 'scene_tree_test.gd', start: 25, end: 44, has: 'func _main', title: 'SceneTreeTest._main(): khung của mọi bộ kiểm thử' },
    pong: { file: 'game/scripts/minigames/pingpong/view/pingpong_pointer.gd', start: 52, end: 70, has: 'func _gui_input', title: 'PingpongPointer: chuột không cần nhấn giữ' },
  },

  stage1: {
    problem: {
      story: 'Phòng gym có ứng dụng hướng dẫn buổi tập. Buổi chạy bộ và buổi yoga đều gồm: điểm danh, khởi động, tập chính, giãn cơ, trả thẻ. Chỉ **tập chính** khác nhau, nhưng mỗi class tự chép lại cả năm bước.',
      pains: [
        'Những bước giống nhau bị chép lại ở từng class.',
        'Thứ tự các bước cũng bị chép. Thêm bước “trả thẻ” thì phải sửa từng class. Sót một class là buổi tập đó thiếu bước.',
        'Nhìn vào code, khó nhận ra hai buổi tập có cùng một quy trình.',
      ],
      before: `class RunWorkout {
  void start() {
    checkIn(); warmUp();
    runTrack();              // chỉ dòng này khác
    stretch(); returnCard();
  }
}

class YogaWorkout {
  void start() {
    checkIn(); warmUp();
    holdPoses();             // chỉ dòng này khác
    stretch(); returnCard();
  }
}
// checkIn(), warmUp(), stretch(), returnCard()
// được chép y hệt trong cả hai class`,
    },
    idea: [
      'Tìm phần **không đổi**: thứ tự các bước, và những bước buổi nào cũng làm giống nhau.',
      'Đặt một tên chung cho bước khác nhau. “Chạy 5 vòng” và “Giữ tư thế” đều là tập chính, gọi chung là `train()`.',
      'Đưa cả quy trình lên class cha, viết trong một phương thức là `start()`. Thứ tự đó là cái khung của quy trình. Phương thức giữ khung gọi là **template method**.',
      'Class con chỉ viết `train()`. Nó không tự gọi bước này. Đến lượt thì class cha gọi.',
    ],
    analogy: {
      text: 'Mẫu đơn xin nghỉ học in sẵn: tiêu đề, lời chào, thứ tự các mục đều cố định. Bạn bắt buộc điền lý do. Ô ghi chú thì điền hay bỏ trống đều được.',
      map: [['Tờ mẫu in sẵn', 'AbstractClass và template method'], ['Ô lý do, bắt buộc', 'primitive operation (bước abstract)'], ['Ô ghi chú, tùy chọn', 'hook'], ['Tờ đơn đã điền của bạn', 'ConcreteClass']],
    },
    after: `abstract class Workout {             // AbstractClass
  public final void start() {        // template method
    checkIn();
    warmUp();
    train();                         // class con viết
    if (needsStretch()) stretch();   // hỏi hook
    returnCard();
  }
  protected abstract void train();   // bắt buộc
  protected boolean needsStretch() { return true; } // hook

  private void checkIn() { /* … */ }
  private void warmUp() { /* … */ }
  private void stretch() { /* … */ }
  private void returnCard() { /* … */ }
}

class RunWorkout extends Workout {
  protected void train() { /* chạy 5 vòng */ }
}
class YogaWorkout extends Workout {
  protected void train() { /* giữ tư thế */ }
  protected boolean needsStretch() { return false; }
}`,
    afterNote: 'Muốn đổi thứ tự hay thêm bước thì chỉ sửa `Workout`. Từ khóa `final` không cho class con viết lại `start()`, nên thứ tự luôn được giữ. Buổi yoga vốn đã là giãn cơ, nên nó dùng hook để bỏ bước `stretch()`.',
    uml: {
      nodes: [
        { id: 'cl', kind: 'class', role: 'Client', name: 'GymApp', members: ['+ open(w: Workout)'], x: 0, y: 0, tip: 'Đóng vai huấn luyện viên nói “bắt đầu”. Nó chỉ gọi `start()`, không gọi lẻ từng bước.' },
        { id: 'ab', kind: 'abstract', role: 'AbstractClass', name: 'Workout', members: ['+ start() {final}', '# train() {abstract}', '# needsStretch() {hook}', '- checkIn()', '- warmUp()'], x: 2, y: 0, tip: 'Tên viết nghiêng vì đây là class trừu tượng. `start()` giữ thứ tự. `train()` là bước bắt buộc class con viết. `needsStretch()` là hook, viết lại hay không tùy ý. Dấu `#` là protected (dành cho class con), dấu `-` là private. Đoạn code vừa chạy bỏ hai từ khóa này cho gọn. Ô này chỉ ghi vài bước chung.' },
        { id: 'a', kind: 'class', role: 'ConcreteClass', name: 'RunWorkout', members: ['# train()'], x: 1, y: 1, tip: 'Chỉ viết bước bắt buộc. Nó không viết lại hook, nên dùng câu trả lời có sẵn: có giãn cơ.' },
        { id: 'b', kind: 'class', role: 'ConcreteClass', name: 'YogaWorkout', members: ['# train()', '# needsStretch()'], x: 3, y: 1, tip: 'Viết bước bắt buộc. Nó còn ghi đè (viết lại) hook để bỏ bước giãn cơ.' },
      ],
      edges: [
        { from: 'cl', to: 'ab', kind: 'depend', label: 'start()', tip: '`GymApp` có dùng tới `Workout`. Nó không cần biết đó là buổi chạy bộ hay yoga.' },
        { from: 'a', to: 'ab', kind: 'inherit', label: '', tip: '`RunWorkout` là một `Workout` (kế thừa, IS-A). Template Method dựa vào kế thừa. Strategy thì khác: nó giữ một object khác (HAS-A).' },
        { from: 'b', to: 'ab', kind: 'inherit', label: '', tip: '`YogaWorkout` cũng là một `Workout`.' },
      ],
    },
    seq: {
      title: 'Một buổi yoga: class cha gọi, class con trả lời',
      actors: [{ id: 'c', name: 'GymApp' }, { id: 'p', name: 'Workout (phần cha)' }, { id: 'y', name: 'YogaWorkout (phần con)' }],
      steps: [
        { from: 'c', to: 'p', msg: 'start()', text: 'Object thật là `YogaWorkout`, nhưng `start()` được viết ở class cha. Hai cột “phần cha” và “phần con” là hai nửa của cùng một object.' },
        { from: 'p', to: 'p', msg: 'checkIn(), warmUp()', text: 'Hai bước chung. Class cha đã viết sẵn nên tự làm.' },
        { from: 'p', to: 'y', msg: 'train()', text: 'Đến bước để trống. Class cha gọi `train()`, bản của `YogaWorkout` chạy. Đó là đa hình. Class con không tự chạy bước này, nó chờ được gọi.' },
        { from: 'p', to: 'y', msg: 'needsStretch()', text: 'Đến hook. Class cha hỏi: có cần giãn cơ không?' },
        { from: 'y', to: 'p', msg: 'false', ret: true, text: 'Yoga trả lời “không”, vì nó đã ghi đè hook. Nếu nó không viết gì, câu trả lời có sẵn là `true`.' },
        { from: 'p', to: 'p', msg: 'returnCard()', text: 'Giãn cơ được bỏ qua, class cha làm bước cuối. Class con đổi được nội dung một bước. Nó không đổi được thứ tự.' },
      ],
    },
    principles: [
      ['Hollywood Principle', '“Đừng gọi chúng tôi, chúng tôi sẽ gọi bạn”: class cha gọi class con khi cần, không phải ngược lại.'],
      ['Tái sử dụng qua kế thừa', 'Khung và bước chung viết một lần ở class cha.'],
      ['Đa hình', 'Cùng lời gọi `train()`, bản của class con nào chạy tùy đối tượng.'],
      ['Open/Closed', 'Thêm buổi tập mới là thêm class con, không sửa `start()`.'],
    ],
    pros: ['Các bước chung và thứ tự chỉ viết một lần.', 'Muốn đổi quy trình thì chỉ sửa class cha.', 'Class con chỉ thay được những bước class cha cho phép.'],
    cons: ['Khung cứng: class con không đổi được thứ tự.', 'Class con gắn chặt với class cha. Sửa class cha có thể ảnh hưởng mọi class con.', 'Object đã tạo ra thì không đổi được sang cách làm khác lúc chạy.', 'Người viết class con phải biết mỗi hook được gọi khi nào.'],
    avoid: 'Khi mỗi loại có một thứ tự khác nhau, vì không còn khung chung. Hoặc khi cần đổi cách làm lúc chương trình đang chạy. Lúc đó hãy nghĩ tới Strategy.',
    recall: [
      ['Trong chuyện phòng gym, phần nào cố định, phần nào để từng lớp điền?', 'Thứ tự các bước là cố định. Dòng “tập chính” thì lớp nào cũng phải điền, đó là bước abstract. Ô “có giãn cơ?” in sẵn “có”, lớp nào muốn thì sửa, đó là hook.'],
      ['Class con viết xong bước của mình rồi. Ai gọi bước đó chạy?', 'Class cha gọi, khi đến lượt. Class con chỉ viết sẵn rồi chờ. Ý này có tên là Hollywood Principle: “Đừng gọi chúng tôi, chúng tôi sẽ gọi bạn”.'],
    ],
    feynman: {
      q: 'Giải thích Template Method cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng phòng gym). Nói rõ: thứ tự nào cố định, bước nào được thay, ai giữ quy trình.',
      points: [
        { id: 'order', label: 'Có một quy trình với thứ tự cố định', w: 4, any: ['thứ tự', 'trình tự', 'quy trình', 'các bước', 'lần lượt', 'cố định', 'khung', 'giống nhau'], hint: 'Kể các bước theo đúng thứ tự.' },
        { id: 'step', label: 'Có bước được làm khác đi', w: 3, any: ['bước + khác', 'chỉ khác', 'tự chọn', 'tùy', 'thay bước', 'thay + bước', 'mỗi + một kiểu', 'khác nhau ở', 'riêng'], hint: 'Bước nào mỗi người làm một kiểu?' },
        { id: 'who', label: 'Nói ai giữ quy trình', w: 3, any: ['quyết định', 'quy định', 'giữ', 'bộ khung', 'người dẫn', 'ban tổ chức', 'không được đổi', 'không đổi được', 'không được đảo', 'gọi tới', 'gọi đến', 'đến lượt', 'theo mẫu'], hint: 'Người làm bước riêng có được đổi thứ tự không?' },
      ],
      model: 'Lễ tốt nghiệp có thứ tự cố định: chào cờ, phát biểu, trao bằng, chụp ảnh. Trường giữ quy trình này. Mỗi khoa chỉ thay bước phát biểu theo cách riêng. Khoa không tự lên sân khấu lúc nào cũng được, mà chờ ban tổ chức gọi đến lượt.',
    },
    cite: [
      { hf: 288, key: 'Code is duplicated', note: 'trước và sau khi áp dụng' },
      { hf: 289, key: 'skeleton of an algorithm', note: 'định nghĩa Template Method' },
      { hf: 283, key: 'declared final', note: 'vì sao template method nên là final' },
      { hf: 292, key: 'empty or default implementation', note: 'hook là gì' },
      { hf: 295, key: 'when to use hooks', note: 'chọn abstract hay hook' },
      { hf: 296, key: 'Hollywood Principle', note: 'Hollywood Principle' },
      { hf: 305, key: 'create and return objects', note: 'Factory Method là dạng đặc biệt' },
      { hf: 308, key: 'outline of an algorithm', note: 'so với Strategy' },
    ],
  },

  stage2: {
    image: { file: 'pool.webp', alt: 'Màn bida trong game: thanh lực đang kéo 53% ở bên trái, bàn bida ở giữa, ô chọn điểm xoáy ở góc phải', cap: 'Ba vùng thao tác: thanh lực (trái), vùng ngắm (bàn bida), ô chọn điểm xoáy (góc phải).' },
    feature: 'Màn bida có ba vùng kéo thả: vùng ngắm, thanh lực và ô chọn điểm xoáy. Vùng nào cũng phải nhận chuột hoặc ngón tay, theo đúng con trỏ đó khi kéo, xử lý khi thả, và **không** đánh nếu hệ thống lấy mất thao tác, ví dụ có cuộc gọi đến.',
    why: 'Quy trình nhấn, kéo, thả giống hệt nhau, chỉ phản ứng ở mỗi bước là khác, và không vùng nào cần đổi cách phản ứng lúc chạy. Vì vậy kế thừa là cách gọn: `PoolPointer` giữ khung, thanh lực và ô xoáy là class con điền phản ứng. Vùng ngắm dùng thẳng `PoolPointer` và phản ứng qua signal (cơ chế báo tin của Godot, học kỹ ở bài Observer).',
    roles: [
      { role: 'AbstractClass', cls: 'PoolPointer', file: V + 'pool_pointer.gd', duty: 'Giữ khung: nhận chuột hoặc ngón tay, rồi gọi hook đúng lúc. Khung nằm trong `_gui_input()`, `_take()`, `_move()`, `_let_go()`, `cancel()`. Class này cũng khai báo năm hook.' },
      { role: 'ConcreteClass', cls: 'PoolPowerBar', file: V + 'pool_power_bar.gd', duty: 'Thanh lực. Kéo càng dài thì lực càng mạnh. Thả ra thì phát signal `shot_asked` để xin đánh. Nó ghi đè cả năm hook.' },
      { role: 'ConcreteClass', cls: 'PoolSpinPicker', file: V + 'pool_spin_picker.gd', duty: 'Ô điểm xoáy. Chạm vào đâu trên hình bi cái thì bi xoáy theo kiểu đó. Nó chỉ ghi đè `_accepts()`, `_pressed()`, `_dragged()`.' },
      { role: 'Client', cls: 'PoolScreen', file: V + 'pool_screen.gd', duty: 'Màn bida, nơi dùng cả ba vùng. Vùng ngắm `aim_pad` không có class con riêng. Nó là một `PoolPointer` dùng thẳng, và `PoolScreen` nghe signal của nó.' },
    ],
    uml: {
      nodes: [
        { id: 'pp', kind: 'class', role: 'AbstractClass', name: 'PoolPointer', file: V + 'pool_pointer.gd', members: ['- _gui_input() _take()', '- _move() _let_go()', '+ cancel()', '# _accepts _pressed _dragged', '# _released _cancelled'], x: 1, y: 0, tip: 'Giữ khung nhấn, kéo, thả. Năm phương thức có dấu `#` là hook, cái nào cũng có sẵn mặc định. Vì vậy class này không trừu tượng, vẫn tạo được object.' },
        { id: 'ct', kind: 'class', role: 'Class của Godot', name: 'Control', engine: true, members: ['_gui_input(event)'], x: 3, y: 0, tip: 'Class có sẵn của Godot cho các thành phần giao diện. Khi có chuột hoặc chạm, Godot tự gọi `_gui_input()`. Đây cũng là một hook, do Godot chừa ra.' },
        { id: 'pb', kind: 'class', role: 'ConcreteClass', name: 'PoolPowerBar', file: V + 'pool_power_bar.gd', members: ['+ shown', '+ enabled', '# _accepts _pressed _dragged', '# _released _cancelled'], x: 0, y: 1, tip: 'Thanh lực. Trong class này không có dòng nào hỏi ngón tay nào hay nút chuột nào. Class cha đã lo phần đó.' },
        { id: 'sp', kind: 'class', role: 'ConcreteClass', name: 'PoolSpinPicker', file: V + 'pool_spin_picker.gd', members: ['+ spin', '+ enabled', '# _accepts _pressed _dragged'], x: 2, y: 1, tip: 'Ô điểm xoáy. Khi thả tay nó không cần làm gì, nên không viết `_released()` và `_cancelled()`. Hook có sẵn mặc định nên bỏ qua được.' },
        { id: 'sc', kind: 'class', role: 'Client', name: 'PoolScreen', file: V + 'pool_screen.gd', members: ['+ aim_pad', '+ power_bar', '+ spin_picker', '+ ask_shot(power)'], x: 1, y: 2, tip: 'Màn bida. Nó ghép ba vùng lại và quyết định khi nào thành một cú đánh.' },
      ],
      edges: [
        { from: 'pp', to: 'ct', kind: 'inherit', label: '', tip: '`PoolPointer` là một `Control` (`extends Control`), nên nhận được chuột và chạm.' },
        { from: 'pb', to: 'pp', kind: 'inherit', label: '', tip: 'Thanh lực là một `PoolPointer` (`extends PoolPointer`).' },
        { from: 'sp', to: 'pp', kind: 'inherit', label: '', tip: 'Ô điểm xoáy cũng là một `PoolPointer`.' },
        { from: 'sc', to: 'pp', kind: 'assoc', label: 'aim_pad', tip: 'Vùng ngắm dùng thẳng `PoolPointer`. `PoolScreen` nghe signal của nó, ví dụ `pointer_dragged`, để xoay gậy.' },
        { from: 'sc', to: 'pb', kind: 'assoc', label: 'power_bar', tip: '`PoolScreen` nghe signal `shot_asked` để đánh. Nó đọc `shown` (lực đang kéo) để vẽ gậy lùi lại.' },
        { from: 'sc', to: 'sp', kind: 'assoc', label: 'spin_picker', tip: 'Khi tạo cú đánh, `PoolScreen` đọc `spin` (độ xoáy đã chọn).' },
      ],
    },
    seq: {
      title: 'Một lần kéo thanh lực (cha và con là cùng một đối tượng)',
      actors: [{ id: 'g', name: 'Godot' }, { id: 'p', name: 'PoolPointer (cha)' }, { id: 'b', name: 'PoolPowerBar (con)' }, { id: 's', name: 'PoolScreen' }],
      steps: [
        { from: 'g', to: 'p', msg: '_gui_input(event)', text: 'Người chơi nhấn vào thanh lực. `PoolPowerBar` không viết `_gui_input()`, nên bản của class cha chạy. Nếu chưa có ngón nào giữ thanh này, class cha gọi `_take()`.', code: { s: 'gui', a: 48, b: 53 } },
        { from: 'p', to: 'b', msg: '_accepts(at)', text: 'Class cha hỏi trước: có nhận cú nhấn này không?', code: { s: 'take', a: 81, b: 83 } },
        { from: 'b', to: 'p', msg: 'enabled', ret: true, text: 'Thanh lực trả lời bằng `enabled`. Giá trị này là true khi đến lượt người chơi.', code: { s: 'bar', a: 36, b: 37 } },
        { from: 'p', to: 'b', msg: '_pressed(at)', text: 'Class cha nhớ ngón tay (hoặc chuột) vào `holder`, rồi mới gọi hook. Thanh lực nhớ chỗ bắt đầu kéo.', code: { s: 'take', a: 84, b: 87 } },
        { from: 'p', to: 'b', msg: '_dragged(at)', text: 'Mỗi lần tay di chuyển, `_move()` gọi hook này. Thanh lực đổi quãng kéo thành lực, là một số từ 0 đến 1.', code: { s: 'take', a: 90, b: 93 } },
        { from: 'p', to: 'b', msg: '_released(at)', text: 'Người chơi thả tay. `_let_go()` xóa `holder` trước, nghĩa là không còn ai giữ. Sau đó nó gọi hook.', code: { s: 'take', a: 96, b: 100 } },
        { from: 'b', to: 's', msg: 'shot_asked(power)', text: 'Kéo quá ngắn thì không tính. Lực từ 0.04 (hằng số `DEAD`) trở lên thì thanh lực phát signal. `PoolScreen` nghe được và chạy `ask_shot()`.', code: { s: 'bar', a: 49, b: 53 } },
        { from: 'p', to: 'b', msg: 'hoặc: _cancelled()', text: 'Trường hợp khác: đang kéo thì có cuộc gọi đến, thao tác bị hủy. Khi đó `cancel()` gọi `_cancelled()`, không gọi `_released()`. Lực về 0 và không có cú đánh.', code: { s: 'cancel', a: 37, b: 42 } },
      ],
    },
    walk: [
      { s: 'take', text: 'Ba phương thức này giữ thứ tự: nhấn, kéo, thả. `_take()` hỏi `_accepts()` trước tiên. Sau đó cả ba làm giống nhau: xong việc chung thì gọi hook, cuối cùng phát signal.', notes: [
        { line: 82, has: '_accepts(at)', t: 'Hỏi class con: có nhận cú nhấn này không? Nếu không thì dừng ngay ở đây.' },
        { line: 85, has: 'accept_event()', t: 'Báo cho Godot biết vùng này đã nhận cú nhấn, đừng đưa cho chỗ khác nữa.' },
        { line: 97, has: 'holder = NONE', t: '`NONE` nghĩa là không còn ngón tay hay chuột nào giữ. Xóa trước rồi mới gọi `_released()`.' }] },
      { s: 'hooks', text: 'Năm hook, tức là năm chỗ class con được viết lại. `_accepts()` có sẵn câu trả lời là true. Bốn hook còn lại để rỗng. Không hook nào bắt buộc.', notes: [] },
      { s: 'bar', text: 'Class con của thanh lực. Nó chỉ nói về lực đánh. Bạn thử tìm chữ “touch” (chạm) hay “mouse” (chuột): không có.', notes: [{ line: 52, has: 'power >= DEAD', t: 'Kéo quá ngắn coi như đổi ý, không đánh.' }] },
      { s: 'main', text: 'Ví dụ thứ hai trong dự án, giống `start()` của phòng gym hơn. Đây là khung chạy kiểm thử, tức là code dùng để kiểm tra game. `_main()` giữ thứ tự từ đầu đến cuối và gọi `run_tests()` của từng bộ kiểm thử.', notes: [{ line: 30, has: 'await run_tests()', t: 'Bước duy nhất mỗi bộ kiểm thử phải tự viết. `await` nghĩa là chờ nó xong rồi mới đi tiếp.' }] },
    ],
    benefits: [
      'Chuột, cảm ứng, nhiều ngón tay và thao tác bị hủy chỉ xử lý ở một file.',
      'Sửa một lỗi con trỏ trong `PoolPointer` là cả ba vùng cùng được sửa.',
      'Phần xử lý thao tác trong class con rất ngắn: `PoolSpinPicker` chỉ cần ba hook.',
    ],
    without: 'Mỗi vùng phải tự chép `_gui_input()` dài hơn 30 dòng cùng `cancel()` và biến `holder`. Ba bản chép dễ lệch nhau: chỉ cần một bản quên `touch.canceled` là cuộc gọi đến giữa lúc kéo có thể thành một cú đánh ngoài ý muốn.',
    withoutCode: `# Phác họa, KHÔNG có trong game
class_name PowerBarAlone extends Control
func _gui_input(event):
	if event is InputEventScreenTouch:
		if event.canceled: shown = 0.0; holder = -1
		elif event.pressed and holder == -1: …
	elif event is InputEventScreenDrag: …
	elif event is InputEventMouseButton: …
# … và SpinPickerAlone, AimPadAlone chép lại y hệt`,
    limits: [
      'GDScript không có `final`: class con có thể viết đè `_take()` hay `_let_go()` mà không bị báo lỗi. Khung chỉ được giữ bằng quy ước và kiểm thử.',
      'Gõ sai tên hook, ví dụ `_relased()`, cũng không báo lỗi: bản mặc định chạy, vùng đó im lặng không phản ứng.',
      'Khung nằm rải ở năm phương thức (`_gui_input()`, `_take()`, `_move()`, `_let_go()`, `cancel()`) vì thao tác kéo dài qua nhiều sự kiện, không gói trong một phương thức như hình vẽ trong sách.',
      'Thuộc tính `enabled` và `_accepts()` được viết giống nhau ở cả hai class con. Phần này còn đưa lên class cha được.',
    ],
    drift: [
      { t: 'Đoạn code báo cáo trích (dòng 37–58) có `power_changed.emit(…)`. Signal này nay đã bị xóa, và bốn phương thức được trích nằm ở dòng 36–53. Ngay ở commit của báo cáo cũng không nơi nào nghe nó: `PoolScreen` đọc thẳng `power_bar.shown`.', s: 'bar' },
      { t: 'Hình 7.11 vẽ thuộc tính `held_at` trong `PoolPointer`. Thuộc tính này không còn. `spin_changed` của `PoolSpinPicker` cũng đã bị xóa.', s: 'take' },
      { t: 'Chú thích hình 7.14 nói hook mặc định không làm gì. Chính xác hơn: bốn hook rỗng, còn `_accepts()` trả true. Hình 7.11 in nghiêng tên hook, mà in nghiêng trong UML nghĩa là abstract; ở đây chúng có thân.', s: 'hooks' },
      { t: 'Báo cáo ghi 170 bộ kiểm thử kế thừa `SceneTreeTest`: đúng ở commit đó. Đếm lại các file có dòng “extends SceneTreeTest” ở code hiện tại: 207 file, gồm 206 bộ kiểm thử và một lớp trung gian `MenuScreensTest` có thêm 2 bộ kế thừa. Tổng là 208 bộ.', s: 'main' },
    ],
    recall: [
      ['Trong game, Template Method dùng để làm gì?', 'Để xử lý thao tác nhấn, kéo, thả ở màn bida. `PoolPointer` là class cha giữ thứ tự. Thanh lực và ô điểm xoáy là hai class con, chỉ viết phản ứng riêng.'],
      ['`PoolPointer` không khai báo abstract, và không có bước nào bắt buộc. Sao vẫn là Template Method?', 'Vì nó vẫn giữ thứ tự và gọi các bước mà class con viết lại. AbstractClass là tên một vai trò, không phải từ khóa bắt buộc. Bước nào cũng có sẵn mặc định nên vùng kéo trên bàn dùng thẳng `PoolPointer` được.'],
    ],
    cite: [{ rp: '7.2.3', note: 'Template Method trong đồ án' }, { s: 'take' }, { s: 'hooks' }, { s: 'bar' }, { s: 'spin' }, { s: 'screen' }, { s: 'main' }],
  },

  quiz: [
    { id: 'tpl-q1', stage: 1, level: 1, core: true, q: 'Dấu hiệu nào gợi ý dùng Template Method?', options: [
      { t: 'Cần đổi thuật toán của một đối tượng ngay lúc chương trình đang chạy', why: 'Đó là thế mạnh của Strategy. Template Method cố định cách làm khi viết class con.' },
      { t: 'Nhiều class có cùng trình tự các bước, chỉ khác nội dung vài bước', ok: true, why: 'Đúng: trình tự đưa lên class cha, phần khác để class con viết.' },
      { t: 'Nhiều đối tượng cần được báo tin khi một đối tượng thay đổi', why: 'Đó là Observer.' },
      { t: 'Nhiều class làm cùng việc nhưng mỗi class có trình tự hoàn toàn khác', why: 'Không có khung chung thì không có gì để đặt ở class cha.' } ] },
    { id: 'tpl-q3', stage: 1, level: 2, core: true, q: 'Khác biệt cốt lõi giữa Template Method và Strategy là gì?', options: [
      { t: 'Template Method thay vài bước bằng kế thừa, Strategy thay trọn cách làm bằng composition', ok: true, why: 'Đúng: khác về cơ chế và về phạm vi phần được thay.' },
      { t: 'Template Method thay trọn cách làm bằng composition, Strategy thay vài bước bằng kế thừa', why: 'Ngược rồi. Nhớ: template là khung, khung nằm ở class cha.' },
      { t: 'Template Method dùng để tạo đối tượng, Strategy dùng để chọn hành vi cho đối tượng', why: 'Tạo đối tượng là việc của Factory Method. Template Method thuộc nhóm hành vi.' },
      { t: 'Template Method cần interface, còn Strategy chỉ cần một class cha có thân mặc định', why: 'Từ khóa không quyết định. Cả hai đều có thể dùng abstract class.' } ] },
    { id: 'tpl-q12', stage: 1, level: 1, core: true, q: 'Class con đã viết xong bước của mình. Ai quyết định khi nào bước đó chạy?', options: [
      { t: 'Class con, nó tự gọi bước của mình khi thấy cần', why: 'Class con chỉ viết nội dung bước rồi chờ được gọi.' },
      { t: 'Bên ngoài, bằng cách gọi lẻ từng bước theo ý mình', why: 'Bên ngoài chỉ nói “bắt đầu”. Thứ tự không thuộc về bên ngoài.' },
      { t: 'Class cha, nó gọi bước đó khi đến lượt', ok: true, why: 'Đúng: class cha giữ thứ tự nên nó gọi. Ý này tên là Hollywood Principle: “Đừng gọi chúng tôi, chúng tôi sẽ gọi bạn”.' },
      { t: 'Bước nào viết trước trong class con thì chạy trước', why: 'Viết trước hay sau trong class con không ảnh hưởng gì. Thứ tự nằm ở class cha.' } ] },
    { id: 'tpl-q11', stage: 2, level: 1, core: true, q: 'Vì sao thao tác kéo thả ở màn bida hợp với Template Method?', options: [
      { t: 'Vì người chơi cần đổi cách kéo ngay giữa trận đấu', why: 'Đổi cách làm lúc đang chạy là thế mạnh của Strategy. Ở đây không vùng nào cần đổi như vậy.' },
      { t: 'Vì nhiều nơi cần được báo tin mỗi khi thả tay', why: 'Báo tin cho nhiều nơi là việc của Observer.' },
      { t: 'Vì mỗi vùng có một thứ tự thao tác hoàn toàn khác', why: 'Nếu vậy thì không có thứ tự chung để đưa lên class cha.' },
      { t: 'Vì các vùng chung thứ tự nhấn, kéo, thả, chỉ khác phản ứng', ok: true, why: 'Đúng: phần giống viết một lần ở class cha, phần khác để class con viết.' } ] },
    { id: 'tpl-q5', stage: 2, level: 1, core: true, q: 'Trong màn bida, class nào là class cha, giữ thứ tự nhấn, kéo, thả?', options: [
      { t: '`PoolScreen`', why: 'Đây là màn bida, nơi ghép các vùng lại và quyết định cú đánh. Nó là Client.' },
      { t: '`PoolPowerBar`', why: 'Đây là ConcreteClass, chỉ viết phần lực đánh.' },
      { t: '`PoolPointer`', ok: true, why: 'Đúng: nó nhận chuột và ngón tay, rồi gọi bước của class con đúng lúc.' },
      { t: '`PoolSpinPicker`', why: 'Đây là ConcreteClass, chỉ viết phần điểm xoáy.' } ] },
    { id: 'tpl-q6', stage: 2, level: 2, s: 'take', q: 'Đang lượt của máy, người chơi nhấn vào thanh lực (`enabled` là false). Đoạn code dừng ở đâu?', options: [
      { t: 'Ở `_accepts(at)`: hook trả false nên `_take()` thoát, không ai giữ thanh lực', ok: true, why: 'Đúng: đây là hook có điều kiện, class con quyết định khung có đi tiếp không.' },
      { t: 'Ở `_pressed(at)`: thanh lực tự kiểm tra `enabled` rồi bỏ qua cú nhấn', why: '`_pressed()` không kiểm tra gì. Nó còn chưa được gọi.' },
      { t: 'Ở `_let_go(at)`: đến lúc thả tay class cha mới biết là không hợp lệ', why: '`holder` chưa được ghi nhận nên `_let_go()` không bao giờ được gọi.' },
      { t: 'Không dừng: cú đánh vẫn được phát, `PoolScreen` sẽ từ chối sau', why: '`ask_shot()` đúng là có kiểm tra lại lượt, nhưng ở đây thao tác đã bị chặn từ đầu.' } ] },
    { id: 'tpl-q7', stage: 2, level: 2, s: 'cancel', q: 'Người chơi đang kéo thanh lực thì có cuộc gọi, hệ thống hủy cú chạm. Điều gì xảy ra?', options: [
      { t: '`_released()` chạy nên cú đánh vẫn được phát với lực hiện tại', why: '`cancel()` không gọi `_released()`. Đó là lý do hai hook được tách riêng.' },
      { t: '`_cancelled()` chạy, lực về 0 và không có cú đánh nào', ok: true, why: 'Đúng: `PoolPowerBar` ghi đè `_cancelled()` để đặt `shown` về 0, không phát `shot_asked`.' },
      { t: 'Không hook nào chạy, thanh lực đứng yên ở mức đang kéo', why: '`_cancelled()` có được gọi, và thanh lực có ghi đè nó.' },
      { t: 'Class cha báo lỗi vì thao tác chưa có bước thả tay', why: 'Hủy là một nhánh bình thường của khung, không phải lỗi.' } ] },
    { id: 'tpl-q8', stage: 2, level: 2, s: 'gui', q: 'Ngón thứ nhất đang giữ thanh lực, ngón thứ hai chạm thêm vào đó. Ngón thứ hai có đổi được lực không?', options: [
      { t: 'Có, vì mỗi cú chạm đều gọi lại `_take()` với chỉ số mới', why: '`_take()` chỉ được gọi khi `holder == NONE`.' },
      { t: 'Có, nhưng chỉ khi ngón thứ hai kéo xa hơn ngón thứ nhất', why: 'Code so chỉ số ngón tay, không so quãng kéo.' },
      { t: 'Không, vì `PoolPowerBar` tự lọc chỉ số ngón tay trong `_dragged()`', why: '`_dragged()` không hề nhận chỉ số ngón tay. Class cha đã lọc xong.' },
      { t: 'Không, vì class cha chỉ nghe con trỏ đang được ghi trong `holder`', ok: true, why: 'Đúng: `drag.index == holder` mới gọi `_move()`. Class con không cần biết chuyện này.' } ] },
    { id: 'tpl-q9', stage: 2, level: 3, s: 'hooks', q: 'Vì sao `aim_pad` dùng thẳng `PoolPointer` mà không cần class con?', options: [
      { t: 'Vì GDScript không cho phép khai báo class trừu tượng', why: 'Godot 4.7 có `@abstract`. Nhưng `PoolPointer` không thể đánh dấu như vậy, vì `aim_pad` cần tạo đối tượng trực tiếp từ nó.' },
      { t: 'Vì mọi hook đều có thân mặc định, còn phản ứng được nối qua signal', ok: true, why: 'Đúng: khung vẫn chạy đủ, `PoolScreen` nghe signal do khung phát ra.' },
      { t: 'Vì `aim_pad` không cần xử lý kéo thả, chỉ hiển thị bàn bida', why: '`aim_pad` là vùng ngắm: kéo trên đó để xoay gậy.' },
      { t: 'Vì `PoolScreen` kế thừa `PoolPointer` và ghi đè hook giúp nó', why: '`PoolScreen` giữ `aim_pad` như một thuộc tính, không kế thừa `PoolPointer`.' } ] },
    { id: 'tpl-q10', stage: 2, level: 3, s: 'main', q: 'Một bộ kiểm thử mới kế thừa `SceneTreeTest` nhưng quên viết `run_tests()`. Chạy riêng file đó thì sao?', options: [
      { t: 'Godot báo lỗi biên dịch vì thiếu phương thức bắt buộc', why: '`run_tests()` có thân `pass`, là hook chứ không phải abstract, nên không bị bắt lỗi.' },
      { t: 'Chương trình treo vì `await` chờ mãi một hàm rỗng', why: '`await` một hàm chạy xong ngay thì đi tiếp ngay.' },
      { t: 'In ra 0 checks, 0 failures và thoát như thành công', ok: true, why: 'Đúng: bản mặc định chạy, không có gì để hỏng. Đây là cái giá khi dùng hook cho bước thật ra bắt buộc.' },
      { t: 'In ra 1 failure vì khung tự phát hiện chưa có kiểm thử', why: '`_main()` không kiểm tra điều đó, nó chỉ đếm `failures`.' } ] },
  ],

  cards: [
    { id: 'tpl-c1', stage: 1, f: 'Template Method là gì, trong một câu?', b: 'Class cha giữ thứ tự các bước. Class con viết nội dung vài bước, nhưng không đổi được thứ tự.' },
    { id: 'tpl-c2', stage: 1, f: 'Bước abstract khác hook ở điểm nào?', b: 'Bước abstract chưa có code, class con **phải** viết. Hook có sẵn code mặc định hoặc để rỗng, class con muốn thì viết lại.' },
    { id: 'tpl-c3', stage: 1, f: 'Hollywood Principle nói gì?', b: '“Đừng gọi chúng tôi, chúng tôi sẽ gọi bạn.” Class con viết sẵn bước của mình rồi chờ. Class cha quyết định khi nào gọi.' },
    { id: 'tpl-c9', stage: 1, f: 'Template Method hay Strategy: câu hỏi phân biệt nhanh?', b: 'Thay vài bước hay thay trọn cách làm? Vài bước, nhờ kế thừa → Template Method. Trọn cách làm, nhờ giữ một object đổi được lúc chạy → Strategy.' },
    { id: 'tpl-c10', stage: 2, f: 'Vì sao thao tác kéo thả ở bida dùng Template Method?', b: 'Các vùng có chung thứ tự nhấn, kéo, thả, chỉ khác phản ứng. Viết phần chung một lần thì không sợ sót, ví dụ lúc có cuộc gọi đến.' },
    { id: 'tpl-c5', stage: 2, f: 'Trong màn bida, class nào là cha, class nào là con?', b: 'Cha giữ thứ tự: `PoolPointer` (AbstractClass). Con viết phản ứng: `PoolPowerBar` là thanh lực, `PoolSpinPicker` là ô điểm xoáy (ConcreteClass).' },
    { id: 'tpl-c7', stage: 2, f: 'GDScript không có `final`. Vì sao đó là điểm yếu?', b: 'Class con lỡ viết đè lên khung thì khung có thể hỏng mà máy không báo lỗi. Nhóm giữ khung bằng quy ước và kiểm thử.' },
    { id: 'tpl-c11', stage: 2, f: '`PoolPointer` không khai báo abstract. Sao vẫn là Template Method?', b: 'AbstractClass là tên **vai trò**. `PoolPointer` giữ thứ tự và gọi các bước class con viết lại, nên đúng vai. Bước nào cũng có sẵn mặc định.' },
  ],

  viva: [
    { id: 'tpl-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Template Method: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'prob', label: 'Vấn đề: nhiều class cùng quy trình nên lặp code', w: 3, any: ['cùng thứ tự', 'cùng một thứ tự', 'chung thứ tự', 'theo một thứ tự', 'làm giống nhau', 'lặp code', 'lặp lại', 'trùng lặp', 'bị lặp', 'code lặp', 'chép lại', 'viết lại nhiều lần', 'cùng quy trình', 'cùng một quy trình', 'quy trình giống', 'chung quy trình', 'cùng trình tự', 'cùng các bước', 'duplicate', 'copy', 'giống hệt nhau', 'code giống', 'bước giống nhau', 'các bước giống', 'bước + y hệt', 'trùng code', 'trùng nhau', 'code trùng', 'phần chung', 'viết hai lần', 'cùng + trình tự', 'cùng + quy trình', 'cùng + luồng', 'giống nhau nhiều', 'quy trình y chang', 'y chang nhau', 'y hệt nhau', 'đi viết lại', 'phần giống nhau', 'chép đi chép lại', 'mỗi + chép', 'tự chép'], hint: 'Trước khi áp dụng, các class trông giống nhau ở đâu?' },
        { id: 'skel', label: 'Class cha giữ khung, tức là thứ tự các bước', w: 4, any: ['skeleton', 'bộ khung', 'khung thuật toán', 'khung + abstract', 'thứ tự + abstract', 'superclass', 'cha giữ', 'cha nắm', 'cha quy định', 'cha quyết định', 'cha điều khiển', 'lên cha', 'lên class cha', 'lên lớp cha', 'khung + ở class cha', 'khung + ở lớp cha', 'khung + trong class cha', 'khung + trong lớp cha', 'khung + của lớp cha', 'khung + của class cha', 'luồng + abstract', 'cha + lần lượt', 'cha + theo thứ tự', 'cha + một hàm', 'cha + một phương thức', 'cha viết', 'chung ở lớp cha', 'chung ở class cha', 'chung lên', 'quy trình + ở class cha', 'quy trình + ở lớp cha', 'thứ tự + ở class cha', 'thứ tự + ở lớp cha', 'thứ tự + trong class cha', 'thứ tự + trong lớp cha', 'abstract + lần lượt', 'trừu tượng + lần lượt', 'method chính', 'hàm chính + cha', 'gom lên', 'cha + từ đầu', 'lịch chung + cha', 'lịch in chung + cha', 'chung nằm ở'], hint: 'Thứ tự các bước được đặt ở đâu?' },
        { id: 'sub', label: 'Class con viết nội dung vài bước', w: 3, any: ['con + ghi đè', 'con + phần khác', 'con + điền', 'con + cài đặt', 'con + hook', 'con + override', 'subclass', 'ghi đè', 'override', 'con viết', 'con tự viết', 'con chỉ viết', 'con làm phần', 'con tự làm', 'con lo phần', 'con định nghĩa', 'con + định nghĩa lại', 'con + viết lại', 'con + tự viết', 'con + tự cài', 'con + viết riêng', 'con chỉ lo', 'con lo'], hint: 'Phần khác nhau được viết ở đâu?' },
      ],
      wrong: [{ any: ['con quyết định thứ tự', 'con giữ khung', 'con giữ thứ tự', 'con tự sắp xếp', 'cha kế thừa', 'cha ghi đè class con', 'cha ghi đè lớp con', 'cha ghi đè con', 'cha ghi đè các bước của', 'cha ghi đè phương thức của'], fix: 'Class con không đổi được thứ tự. Nó chỉ viết nội dung các bước, còn thứ tự do **class cha** giữ.' }],
      model: 'Template Method dùng khi nhiều class có cùng một quy trình, chỉ khác nhau ở vài bước, nên code bị trùng lặp. Ta đưa bộ khung của thuật toán, tức là thứ tự các bước, vào một phương thức của lớp cha. Những bước giống nhau lớp cha viết sẵn. Những bước khác nhau để lớp con ghi đè, dưới dạng phương thức abstract hoặc hook. Khi chạy, lớp cha gọi lớp con đúng lúc, nên lớp con đổi được nội dung bước nhưng không đổi được khung.',
      memo: 'Cha giữ khung, con điền chỗ trống.',
      follow: [
        { miss: 'sub', q: 'Trong các bước để lại cho class con, bước nào bắt buộc viết, bước nào không?', points: [
          { id: 'abs', label: 'Bước abstract thì bắt buộc', w: 5, any: ['abstract', 'trừu tượng', 'primitive', 'phải cài đặt', 'không có thân', 'không có code', 'class con phải viết', 'lớp con phải viết', 'con nào cũng phải', 'con phải viết', 'con phải cài'], hint: 'Phương thức không có thân gọi là gì?' },
          { id: 'hook', label: 'Hook có mặc định nên tùy chọn', w: 5, any: ['hook', 'mặc định', 'thân rỗng', 'tùy chọn', 'default', 'có sẵn', 'viết sẵn', 'thích thì', 'muốn thì', 'khi muốn', 'tùy ý', 'có cũng được'], hint: 'Phương thức có sẵn thân, ghi đè hay không cũng được, gọi là gì?' } ],
          swap: 'Bạn đang nói ngược. Bước abstract chưa có nội dung nên bắt buộc viết. Hook có sẵn mặc định nên viết hay không cũng được.',
          sides: [{ name: ['abstract', 'trừu tượng'], says: ['bắt buộc', 'phải viết', 'phải cài', 'phải điền', 'không có thân', 'chưa có code', 'chưa có nội dung', 'để trống'] }, { name: ['hook'], says: ['tùy', 'không bắt buộc', 'không cần viết', 'có sẵn', 'mặc định', 'muốn thì', 'thích thì', 'có cũng được', 'không viết cũng'] }],
          model: 'Bước abstract không có thân nên lớp con bắt buộc phải viết. Hook có sẵn thân rỗng hoặc giá trị mặc định, lớp con ghi đè khi cần.' },
        { q: 'Hollywood Principle là gì và nó nằm ở đâu trong pattern này?', points: [
          { id: 'say', label: 'Đừng gọi chúng tôi, chúng tôi sẽ gọi bạn', w: 4, any: ['đừng gọi', 'chúng tôi sẽ gọi', 'sẽ gọi bạn', 'don\'t call us', 'call you', 'đảo chiều', 'đảo ngược'], hint: 'Câu nói nổi tiếng của nhà tuyển diễn viên là gì?' },
          { id: 'where', label: 'Lớp cha gọi bước của lớp con', w: 6, any: ['cha gọi', 'cha chủ động', 'cha điều khiển', 'cha quyết định', 'con được gọi', 'con không tự gọi', 'superclass gọi', 'cha nắm', 'chờ được gọi', 'gọi xuống', 'gọi hàm của lớp con', 'gọi hàm của class con', 'không gọi ngược', 'cha chạy', 'cha + gọi', 'cấp cao'], hint: 'Ai gọi ai?' } ],
          wrong: [
            { any: ['con gọi class cha', 'con gọi lớp cha', 'con gọi cha', 'con gọi lên', 'con chủ động gọi', 'con tự gọi'], fix: 'Ngược rồi. **Class cha** gọi bước của class con khi đến lượt.' },
            { any: ['cha chờ', 'cha ngồi chờ', 'cha được gọi', 'cha đợi'], fix: 'Bên ngồi chờ là **class con**. Nó viết sẵn bước của mình rồi đợi class cha gọi.' }],
          model: 'Nguyên tắc nói: đừng gọi chúng tôi, chúng tôi sẽ gọi bạn. Ở đây lớp cha gọi các bước của lớp con khi cần, còn lớp con không tự điều khiển trình tự.' },
      ] },
    { id: 'tpl-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Template Method cho thao tác kéo thả ở bida? Nếu không dùng thì sao?',
      points: [
        { id: 'same', label: 'Các vùng có chung thứ tự nhấn, kéo, thả, chỉ khác phản ứng', w: 3, any: ['nhấn + kéo + thả', 'bấm + kéo + thả', 'chạm + kéo + thả', 'kéo thả', 'kéo + thả', 'cùng trình tự', 'chung trình tự', 'cùng thứ tự', 'chung thứ tự', 'cùng một thứ tự', 'cùng quy trình', 'chung quy trình', 'cùng một quy trình', 'cùng các bước', 'giống nhau', 'giống hệt', 'y hệt', 'y chang', 'thao tác giống', 'khác phản ứng', 'phản ứng khác', 'phản ứng + khác', 'cùng kiểu thao tác', 'như nhau'], hint: 'Thanh lực và ô điểm xoáy giống nhau ở chỗ nào?' },
        { id: 'bad', label: 'Không dùng: mỗi vùng tự chép phần nhận chuột và ngón tay, sót một chỗ là sinh lỗi', w: 4, any: ['chép', 'copy', 'lặp lại', 'lặp code', 'bị lặp', 'trùng lặp', 'code trùng', 'trùng code', 'viết đi viết lại', 'viết lại nhiều', 'viết nhiều lần', 'viết ba lần', 'viết hai lần', 'viết lại từ đầu', 'sót', 'quên một', 'bị quên', 'dễ quên', 'sửa nhiều chỗ', 'sửa nhiều nơi', 'sửa từng', 'ngoài ý muốn', 'đánh nhầm', 'tự đánh', 'cuộc gọi', 'bị cắt ngang', 'lệch nhau', 'mỗi vùng phải', 'mỗi chỗ phải', 'mỗi class phải', 'vùng nào cũng phải', 'phải tự viết', 'tự xử lý', 'sửa ở nhiều', 'viết ở nhiều'], hint: 'Thử để mỗi vùng tự lo phần nhận ngón tay, rồi có cuộc gọi đến.' },
        { id: 'good', label: 'Dùng rồi: phần chung viết một lần ở class cha, class con chỉ viết phản ứng riêng', w: 3, any: ['một lần', 'viết một chỗ', 'nằm một chỗ', 'nằm ở một chỗ', 'sửa một chỗ', 'gom', 'cha lo', 'cha đã', 'cha xử lý', 'cha giữ', 'cha viết', 'cha nhận', 'cha làm', 'ở class cha', 'ở lớp cha', 'lên class cha', 'lên lớp cha', 'lên cha', 'dùng lại', 'tái sử dụng', 'con chỉ', 'chỉ viết phần', 'chỉ viết phản ứng', 'chỉ cần viết', 'phản ứng riêng', 'phần riêng', 'thừa hưởng', 'có sẵn', 'đúng một chỗ', 'lên poolpointer', 'ở poolpointer'], hint: 'Phần giống nhau được viết ở đâu, mấy lần?' },
      ],
      wrong: [{ any: ['chạy nhanh hơn', 'game nhanh hơn', 'tăng tốc độ'], fix: 'Template Method không làm game chạy nhanh hơn. Nó giúp phần chung chỉ phải viết và sửa một lần.' }],
      model: 'Trong màn bida, thanh lực và ô điểm xoáy có chung một thứ tự: nhấn, kéo, thả. Chỉ phản ứng ở mỗi bước là khác. Nếu không dùng Template Method, mỗi vùng phải tự chép phần nhận chuột, ngón tay và thao tác bị cắt ngang. Sót một chỗ thì cuộc gọi đến giữa lúc kéo có thể thành một cú đánh ngoài ý muốn. Em đưa phần chung lên class cha PoolPointer và viết đúng một lần. Class con chỉ viết phản ứng của riêng nó, nên rất ngắn.',
      memo: 'Cùng thứ tự thì để cha viết một lần.',
      follow: [
        { miss: 'bad', q: 'Vậy để mỗi vùng tự viết phần nhận chuột và ngón tay thì có gì không ổn?', points: [
          { id: 'dup', label: 'Code bị chép nhiều nơi, sửa hay thêm dễ sót một nơi', w: 10, any: ['chép', 'copy', 'lặp', 'trùng', 'sót', 'quên', 'sửa nhiều', 'sửa từng', 'nhiều chỗ', 'nhiều nơi', 'lệch nhau', 'dễ sai', 'khó sửa', 'cuộc gọi', 'ngoài ý muốn', 'dài'], hint: 'Phòng gym thêm bước trả thẻ, chuyện gì xảy ra với tờ yoga?' } ],
          model: 'Cùng một đoạn code bị chép ở nhiều nơi. Khi sửa hay thêm một bước thì dễ sót một nơi. Ví dụ thanh lực quên xử lý cuộc gọi đến thì có thể tự đánh.' },
        { q: 'Sao em không dùng Strategy cho chỗ này?', points: [
          { id: 'order', label: 'Các vùng có chung thứ tự, chỉ khác vài phản ứng', w: 5, any: ['chung thứ tự', 'cùng thứ tự', 'chung trình tự', 'cùng trình tự', 'cùng một thứ tự', 'chung một thứ tự', 'cùng quy trình', 'chung quy trình', 'chung khung', 'cùng khung', 'giống nhau', 'vài bước', 'vài phản ứng', 'chỉ khác', 'phản ứng khác', 'nhấn + thả', 'kéo + thả'], hint: 'Các vùng khác nhau cả cách làm, hay chỉ vài bước?' },
          { id: 'run', label: 'Không vùng nào cần đổi cách phản ứng lúc đang chạy', w: 5, any: ['lúc chạy', 'đang chạy', 'khi chạy', 'runtime', 'không cần đổi', 'không phải đổi', 'không đổi', 'không cần thay', 'không bao giờ đổi', 'giữa chừng', 'giữa trận', 'cố định', 'luôn là', 'mãi là'], hint: 'Thanh lực có lúc nào biến thành ô điểm xoáy không?' } ],
          model: 'Các vùng có chung thứ tự, chỉ khác vài phản ứng. Cũng không vùng nào cần đổi cách phản ứng lúc đang chạy. Vì vậy kế thừa là cách gọn hơn.' },
      ] },
    { id: 'tpl-v2', level: 'co-ban', kind: 'khac', q: 'Template Method khác Strategy ở chỗ nào? Khi nào em chọn cái nào?',
      points: [
        { id: 'mech', label: 'Kế thừa so với giữ một object (composition)', w: 4, any: ['kế thừa + gắn', 'kế thừa + nhờ', 'kế thừa + thay cả object', 'kế thừa + composition', 'kế thừa + kết hợp', 'kế thừa + ủy quyền', 'kế thừa + giữ', 'kế thừa + đối tượng', 'kế thừa + cắm', 'kế thừa + interface', 'inheritance + composition', 'is-a + has-a', 'lớp con + đối tượng', 'class con + đối tượng', 'inheritance + giữ', 'kế thừa + has-a', 'extends + composition', 'kế thừa + cầm', 'kế thừa + chứa', 'kế thừa + truyền', 'kế thừa + object', 'extends + giữ', 'extends + has-a', 'class cha + object', 'lớp cha + object', 'class con + object', 'lớp con + object', 'class cha + đối tượng', 'lớp cha + đối tượng'], hint: 'Bên nào dùng class cha và class con, bên nào giữ một object khác?' },
        { id: 'scope', label: 'Thay vài bước so với thay trọn cách làm', w: 3, any: ['điền vào chỗ', 'điền phần', 'cả chuyến', 'trọn cách làm', 'chỗ trống', 'vài bước', 'một số bước', 'một vài bước', 'từng bước', 'một bước', 'trọn thuật toán', 'cả thuật toán', 'toàn bộ thuật toán', 'nguyên thuật toán', 'trọn vẹn', 'cả cách làm', 'vài chỗ', 'mấy bước', 'mấy chỗ', 'cách làm hoàn chỉnh', 'thuật toán hoàn chỉnh', 'nguyên cả', 'thay nguyên', 'thay hết', 'một phần', 'vài phần', 'mấy phần', 'từng phần', 'trọn gói', 'trọn bộ', 'cả gói', 'toàn bộ', 'nguyên cái'], hint: 'Phần được thay lớn cỡ nào?' },
        { id: 'time', label: 'Cố định khi viết code so với đổi được lúc chạy', w: 3, any: ['lúc chạy', 'khi chạy', 'đang chạy', 'runtime', 'biên dịch', 'compile', 'đổi linh hoạt', 'linh hoạt hơn', 'bất cứ lúc nào', 'bất kỳ lúc nào', 'không đổi kiểu được', 'chuyển đổi qua lại', 'đổi qua lại', 'lúc đang chạy', 'giữa chừng', 'không đổi được', 'đổi giữa', 'trong lúc', 'lúc chương trình', 'lúc nào cũng được', 'là cố định', 'không đổi sang'], hint: 'Có đổi được khi chương trình đang chạy không?' },
      ],
      wrong: [
        // Nói ngược cả hai bên thì sides lo. Ở đây chỉ bắt câu đúng gần hết mà lẫn một ý.
        { any: ['strategy dùng kế thừa', 'strategy cũng kế thừa', 'strategy cũng dùng kế thừa', 'strategy thay vài bước', 'template method cũng đổi được', 'template method đổi được lúc', 'template method đổi lúc chạy', 'strategy không đổi được'], fix: 'Lẫn một ý rồi. **Kế thừa** và vài bước là của Template Method. Giữ một object và đổi được **lúc chạy** là của Strategy.' },
      ],
      swap: 'Bạn đang nói ngược. Template Method dùng kế thừa: class cha giữ thứ tự, class con chỉ thay vài bước. Strategy mới là giữ một object, thay trọn cách làm và đổi được lúc chạy.',
      sides: SIDES,
      model: 'Template Method dùng kế thừa: class cha giữ thứ tự, class con chỉ thay vài bước. Cách làm đã gắn vào class con thì lúc chạy không đổi được. Strategy dùng composition: giữ một object rồi nhờ nó làm, nên thay trọn cách làm và đổi được lúc chạy. Em chọn Template Method khi các loại có chung thứ tự các bước. Em chọn Strategy khi cần thay cả cách làm hoặc đổi linh hoạt. Trong đồ án, kéo thả ở bida là Template Method, còn luật chấm điểm là Strategy.',
      memo: 'Template: kế thừa, vài bước. Strategy: cắm vào, trọn gói.',
      follow: [
        { miss: 'mech', q: 'Pattern nào dựa vào class cha và class con, pattern nào giữ một object khác? Nói rõ ai với ai.', points: [
          { id: 'inh', label: 'Template Method: class con kế thừa class cha', w: 5, any: ['kế thừa', 'tam giác', 'is-a', 'inheritance', 'extends', 'từ con lên cha', 'cha con', 'cha và con', 'cha với con'], hint: 'Lớp con nối với lớp cha bằng quan hệ gì?' },
          { id: 'has', label: 'Strategy: Context giữ một object là cách làm', w: 5, any: ['strategy + giữ', 'giữ một object', 'giữ object', 'giữ một đối tượng', 'giữ một cách làm', 'context giữ', 'has-a', 'hình thoi', 'composition', 'aggregation', 'context + tham chiếu', 'context có', 'từ context', 'context chứa', 'context nối', 'context + nối', 'context + chứa', 'context + đường'], hint: 'Trong Strategy, quầy thu ngân làm gì với tấm thẻ?' } ],
          sides: SIDES, swap: 'Bạn đang nói ngược. Template Method dựa vào class cha và class con. Strategy mới là bên giữ một object rồi nhờ nó làm.',
          model: 'Template Method dựa vào kế thừa: class con kế thừa class cha và viết lại vài bước. Strategy thì Context giữ một object là cách làm, rồi nhờ object đó làm giúp.' },
        { q: 'Còn Factory Method? Nó cũng là phương thức để class con ghi đè.', points: [
          { id: 'make', label: 'Factory Method chuyên tạo đối tượng', w: 6, any: ['tạo đối tượng', 'tạo ra đối tượng', 'khởi tạo', 'tạo object', 'tạo sản phẩm', 'creational', 'trả về đối tượng', 'new ra', 'tạo ra object', 'đối tượng mới', 'object mới', 'trả về một đối tượng', 'trả về object', 'tạo ra một', 'sinh ra', 'instance', 'sản phẩm', 'tạo ra', 'để tạo', 'chuyên tạo', 'tạo một', 'hàm tạo', 'trả về + object', 'trả về + đối tượng', 'tạo + đối tượng', 'tạo + object'], hint: 'Phương thức đó trả về cái gì?' },
          { id: 'part', label: 'Thường là một bước trong template method', w: 4, any: ['một bước', 'dạng đặc biệt', 'trường hợp riêng', 'nằm trong', 'chuyên biệt', 'là bước', 'trường hợp đặc biệt', 'bước tạo', 'một mảnh', 'bên trong + quy trình', 'nằm bên trong', 'một dạng', 'một phần của'], hint: 'Factory Method thường được gọi từ đâu?' } ],
          model: 'Factory Method chuyên tạo đối tượng: lớp con quyết định tạo class nào. Nó thường là một bước nằm trong một template method, nên có thể xem là dạng đặc biệt.' },
      ] },
    { id: 'tpl-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Template Method ở đâu? Class nào là cha, class nào là con, và kể một vài hook.',
      points: [
        { id: 'feat', label: 'Tính năng: thao tác nhấn, kéo, thả ở bida', w: 2, any: ['bida', 'bi-a', 'pool', 'kéo thả', 'kéo + thả', 'bi a', 'billiard'], hint: 'Màn chơi nào, thao tác nào?' },
        { id: 'abs', label: 'AbstractClass là PoolPointer', w: 3, any: ['poolpointer', 'pool_pointer', 'pool pointer'], hint: 'Class nào nhận chuột và ngón tay cho cả ba vùng?' },
        { id: 'con', label: 'ConcreteClass là PoolPowerBar, PoolSpinPicker', w: 3, any: ['poolpowerbar', 'poolspinpicker', 'pool_power_bar', 'pool_spin_picker', 'powerbar', 'spinpicker', 'power bar', 'spin picker', 'thanh lực + kế thừa', 'thanh lực + lớp con', 'thanh lực + class con'], hint: 'Thanh lực và ô xoáy là class nào?' },
        { id: 'hook', label: 'Kể được hook', w: 2, any: ['_accepts', '_pressed', '_dragged', '_released', '_cancelled', 'accepts', 'pressed', 'dragged', 'released', 'cancelled'], hint: 'Class con ghi đè những phương thức nào?' },
      ],
      wrong: [{ any: ['poolscreen là lớp cha', 'poolscreen là class cha', 'poolscreen là abstractclass', 'poolscreen giữ khung', 'poolpowerbar là lớp cha', 'poolpowerbar là abstractclass'], fix: '`PoolScreen` là Client, `PoolPowerBar` là ConcreteClass. Lớp cha giữ khung là `PoolPointer`.' }],
      model: 'Nhóm dùng Template Method cho thao tác nhấn, kéo, thả ở màn bida. AbstractClass là PoolPointer: nó nhận chuột và cảm ứng, theo dõi con trỏ và giữ thứ tự xử lý. ConcreteClass là PoolPowerBar, đổi quãng kéo thành lực đánh, và PoolSpinPicker, đổi chỗ chạm thành độ xoáy. Các hook là _accepts, _pressed, _dragged, _released và _cancelled, đều có thân mặc định. PoolScreen là Client; vùng ngắm aim_pad dùng thẳng PoolPointer.',
      memo: 'PoolPointer giữ tay, thanh lực và ô xoáy phản ứng.',
      follow: [
        { miss: 'con', q: 'Kể một class con cụ thể và cho biết nó làm gì ở bước kéo?', points: [
          { id: 'name', label: 'Tên class con', w: 5, any: ['powerbar', 'power bar', 'spinpicker', 'spin picker', 'pool_power_bar', 'pool_spin_picker', 'thanh lực', 'ô xoáy', 'điểm xoáy'], hint: 'Thanh lực là class nào?' },
          { id: 'do', label: 'Việc làm khi kéo', w: 5, any: ['quãng kéo', 'lực đánh', 'mức lực', 'tính lực', 'thành lực', 'shown', 'độ xoáy', 'dấu đỏ', 'chấm đỏ', 'đặt điểm', 'spin', 'ra lực', 'lực mạnh', 'kéo xuống bao', 'mức kéo', 'chấm xoáy', 'mạnh hay nhẹ', 'mạnh nhẹ', 'vị trí chạm', 'chỗ chạm', 'bao nhiêu lực'], hint: 'Kéo xuống thì con số nào đổi?' } ],
          model: 'PoolPowerBar là thanh lực. Trong _dragged, nó đổi quãng kéo thành lực đánh từ 0 đến 1 và lưu vào shown.' },
        { q: 'Ngoài bida, đồ án còn dùng Template Method ở đâu?', points: [
          { id: 'test', label: 'Bộ kiểm thử, class SceneTreeTest', w: 5, any: ['scenetreetest', 'scene_tree_test', 'kiểm thử', 'test'], hint: 'Phần nào của dự án có hàng trăm file cùng một quy trình chạy?' },
          { id: 'steps', label: '_main() giữ quy trình, mỗi bộ viết run_tests()', w: 5, any: ['run_tests', '_main', 'chuẩn bị + in kết quả', 'in kết quả', 'ghi đè', 'dựng môi trường', 'khung cố định', 'chỉ override một hàm', 'chỉ viết một hàm', 'chạy + in ra', 'con chỉ override', 'bộ test chỉ viết', 'con + viết', 'mỗi bộ + viết', 'báo kết quả', 'mỗi bộ + tự'], hint: 'Phương thức nào cố định, phương thức nào mỗi bộ tự viết?' } ],
          model: 'Ở bộ kiểm thử: SceneTreeTest có _main giữ quy trình chuẩn bị, chạy, in kết quả rồi thoát. Mỗi bộ kiểm thử chỉ ghi đè run_tests.' },
      ] },
    { id: 'tpl-v4', level: 'ung-dung', s: 'take', q: 'Dựa vào đoạn code, hãy kể một lần người chơi kéo thanh lực rồi thả tay: ai gọi ai, theo thứ tự nào?',
      points: [
        { id: 'recv', label: 'Lớp cha nhận sự kiện trong _gui_input()', w: 2, any: ['_gui_input', 'gui input', 'nhận sự kiện', 'bắt sự kiện', 'nhận event', 'cha nhận', 'poolpointer nhận', 'godot gọi', 'nhận input', 'cha + sự kiện', 'cha + input', 'poolpointer + sự kiện', 'poolpointer + input'], hint: 'Sự kiện chuột vào phương thức nào đầu tiên?' },
        { id: 'acc', label: 'Hỏi _accepts() trước khi nhận', w: 3, any: ['_accepts', 'accepts', 'được phép', 'cho phép', 'có nhận', 'enabled', 'đến lượt', 'tới lượt', 'đúng lượt', 'hỏi class con', 'hỏi lớp con', 'hỏi thanh lực', 'có cho', 'cho bấm', 'lượt của', 'hỏi xem', 'hỏi + lượt', 'kiểm tra + lượt', 'có được nhấn', 'có được kéo'], hint: '`_take()` hỏi class con điều gì trước?' },
        { id: 'order', label: 'Gọi lần lượt _pressed, _dragged, _released', w: 3, any: ['_pressed + _dragged', '_pressed + _released', 'pressed + released', 'pressed + dragged', '_dragged + _released', 'nhấn + kéo + thả', 'bấm + kéo + thả', 'chạm + kéo + thả', 'chạm + kéo + nhấc', 'nhấn + di chuyển + thả', 'nhấn + kéo + buông', 'nhấn + kéo + nhấc'], hint: 'Ba khoảnh khắc nhấn, kéo, thả ứng với hook nào?' },
        { id: 'shot', label: 'Đủ lực thì phát shot_asked cho PoolScreen', w: 2, any: ['shot_asked', 'shot asked', 'ngưỡng', 'dead', 'đủ mạnh', 'đủ lực', 'phát signal', 'phát tín hiệu', 'poolscreen', 'ask_shot', 'báo cho màn', 'vượt ngưỡng', 'lực đủ', 'emit', 'báo lên', 'báo ra ngoài', 'màn hình bida', 'signal'], hint: 'Thả tay xong, thanh lực báo cho ai?' },
      ],
      wrong: [{ any: ['thanh lực tự gọi _take', 'powerbar gọi _take', 'lớp con gọi _take', 'class con gọi _take'], fix: 'Class con không gọi khung. `_gui_input()` của lớp cha gọi `_take()`, rồi lớp cha mới gọi hook của class con.' }],
      model: 'Godot đưa sự kiện nhấn vào _gui_input, viết ở lớp cha PoolPointer. Lớp cha gọi _take, hỏi _accepts của thanh lực xem có đúng lượt không. Nếu được, nó ghi con trỏ vào holder rồi gọi _pressed. Mỗi lần kéo, _move gọi _dragged để thanh lực cập nhật mức lực. Khi thả, _let_go xóa holder rồi gọi _released. Nếu lực đạt ngưỡng DEAD, thanh lực phát signal shot_asked và PoolScreen thực hiện cú đánh.',
      memo: 'Hỏi, nhấn, kéo, thả: cha gọi, con đáp.',
      follow: [
        { q: 'Đang kéo mà có cuộc gọi đến, hệ thống hủy cú chạm. Cú đánh có xảy ra không, vì sao?', points: [
          { id: 'no', label: 'Không, lực về 0', w: 4, any: ['không đánh', 'không xảy ra', 'không có cú đánh', 'không phát', 'về 0', 'không bắn', 'bị bỏ', 'dạ không', 'không ạ', 'không diễn ra', 'không có signal', 'không tính là đánh', 'lực về', 'reset lực', 'lực bằng không', 'lực bằng 0', 'sẽ không đánh', 'chẳng đánh'], hint: 'Người chơi có chủ ý đánh không?' },
          { id: 'why', label: 'Khung gọi cancel() và _cancelled(), không gọi _released()', w: 6, any: ['_cancelled', 'cancelled', 'cancel()', 'cancel', 'nhánh hủy', 'hook hủy', 'không gọi _released'], hint: 'Hook nào chạy thay cho `_released()`?' } ],
          model: 'Không. Lớp cha thấy cú chạm bị hủy nên gọi cancel, hook _cancelled chạy thay cho _released. Thanh lực về 0 và không phát shot_asked.' },
        { q: 'Ngón tay thứ hai chạm vào thanh lực khi ngón thứ nhất đang giữ. Đoạn nào xử lý, class con có phải biết không?', points: [
          { id: 'hold', label: 'Lớp cha so với holder nên bỏ qua', w: 6, any: ['holder', 'đang giữ', 'bỏ qua', 'chỉ số ngón', 'index', 'lờ đi', 'ngón đầu tiên', 'nhớ ngón', 'lưu số', 'ngón khác', 'không khớp', 'ngón đầu', 'id ngón'], hint: 'Biến nào nhớ con trỏ đang giữ?' },
          { id: 'noknow', label: 'Class con không cần biết', w: 4, any: ['không cần biết', 'không phải biết', 'cha lo', 'cha đã', 'cha xử lý', 'không cần quan tâm', 'không hề biết', 'không biết có', 'cha giải quyết', 'khỏi quan tâm', 'khỏi biết', 'con không cần', 'con không phải', 'con không biết', 'con không quan tâm', 'cha làm', 'không hay biết'], hint: '`_dragged()` có nhận chỉ số ngón tay không?' } ],
          model: 'Lớp cha nhớ ngón đang giữ trong holder. Ngón khác không khớp nên bị bỏ qua ngay trong _gui_input. Class con không cần biết chuyện này.' },
      ] },
    { id: 'tpl-v5', level: 'tinh-huong', q: 'Muốn thêm vào màn bida một thanh kéo mới, dùng để chỉnh độ nâng của gậy (góc nâng). Em phải viết gì, và phần nào không phải viết lại?',
      points: [
        { id: 'sub', label: 'Viết class con mới của PoolPointer', w: 4, any: ['class con', 'lớp con', 'extends poolpointer', 'kế thừa poolpointer', 'kế thừa pool_pointer', 'kế thừa từ poolpointer', 'class mới + poolpointer', 'lớp mới + poolpointer', 'subclass', 'kế thừa + poolpointer', 'extends + poolpointer', 'lớp mới', 'class mới'], hint: 'Thanh mới có quan hệ gì với `PoolPointer`?' },
        { id: 'hook', label: 'Chỉ ghi đè những hook cần', w: 3, any: ['ghi đè', 'override', '_dragged', '_pressed', 'hook', 'viết lại các bước', 'chỉ viết lại', 'viết lại những chỗ', 'viết hàm kéo', 'viết phản ứng', 'định nghĩa lại', 'viết lại phần', 'viết lại hàm', 'phần kéo', 'hàm kéo', 'xử lý kéo'], hint: 'Phản ứng khi kéo đặt vào phương thức nào?' },
        { id: 'free', label: 'Không viết lại phần chuột, cảm ứng, hủy thao tác', w: 3, any: ['dùng lại', 'tái sử dụng', 'thừa hưởng', 'lớp cha lo', 'class cha lo', 'không phải viết + chuột', 'không cần viết + chuột', 'không phải viết + cảm ứng', 'không cần viết + cảm ứng', 'không phải viết lại', 'không viết lại', 'làm sẵn', 'khỏi viết', 'xài của class cha', 'cha đã', 'cha xử lý', 'xài lại', 'đã lo', 'nằm ở lớp cha', 'nằm ở class cha', 'được hưởng', 'cha làm', 'không phải lo', 'không cần lo', 'khỏi lo', 'khỏi làm', 'không cần viết lại', 'cha + có sẵn', 'cha có rồi', 'đã có sẵn', 'có luôn phần', 'phần không phải viết', 'poolpointer đã', 'poolpointer lo'], hint: 'Phần nào class cha đã làm hộ?' },
      ],
      wrong: [{ any: ['thêm if vào poolpointer', 'thêm nhánh vào poolpointer', 'sửa poolpointer để', 'thêm vào _gui_input của poolpointer'], fix: 'Không sửa `PoolPointer`. Thêm phản ứng vào class cha sẽ ảnh hưởng cả ba vùng đang chạy. Viết class con.' }],
      model: 'Em viết một class con mới của PoolPointer. Trong đó em ghi đè _accepts để chỉ nhận khi đến lượt, _pressed và _dragged để đổi quãng kéo thành góc nâng, và _draw để vẽ thanh. Em không phải viết phần nhận chuột, cảm ứng, theo dõi ngón tay hay hủy thao tác, vì lớp cha đã có sẵn. PoolPointer không phải sửa. Sau đó em thêm node vào scene bida và cho PoolScreen đọc góc đó. Muốn góc nâng đổi được đường bi thì còn phải thêm tham số vào PoolShot và mô phỏng, nhưng đó là việc của luật chơi, không phải của thao tác kéo.',
      memo: 'Con mới, hook cần thiết, cha giữ nguyên.',
      follow: [
        { miss: 'free', q: 'Người chơi dùng điện thoại, kéo thanh mới rồi bị cuộc gọi cắt ngang. Em có phải viết code cho việc đó không?', points: [
          { id: 'no', label: 'Không, lớp cha nhận ra thao tác bị hủy', w: 6, any: ['không phải', 'không cần', 'cha lo', 'cha xử lý', 'cha đã', 'có sẵn', 'poolpointer', 'dạ không', 'khỏi viết', 'cha đọc', 'cha làm', 'tự lo', 'cha + hủy'], hint: 'Ai đọc `touch.canceled`?' },
          { id: 'opt', label: 'Chỉ ghi đè _cancelled() nếu muốn trả thanh về chỗ cũ', w: 4, any: ['_cancelled', 'cancelled', 'nếu muốn', 'trả về', 'hook', 'vị trí cũ', 'vị trí ban đầu', 'chỗ cũ', 'khi muốn', 'nếu cần'], hint: 'Muốn thanh trở về vị trí cũ thì dùng hook nào?' } ],
          model: 'Không phải viết phần phát hiện, lớp cha PoolPointer đã xử lý. Em chỉ ghi đè hook _cancelled nếu muốn trả thanh về vị trí cũ.' },
        { q: 'Em gõ nhầm tên hook thành `_relased()`. Godot có báo lỗi không?', points: [
          { id: 'no', label: 'Không báo lỗi', w: 5, any: ['không báo', 'không có lỗi', 'không lỗi', 'im lặng', 'âm thầm', 'không phát hiện', 'không cảnh báo', 'không nhắc', 'không bị lỗi', 'không có cảnh báo', 'chẳng báo', 'không hiện lỗi', 'hàm mới', 'vẫn chạy', 'không gạch đỏ', 'coi đó là hàm', 'tên hàm nào cũng', 'im re', 'hàm tự đặt', 'hàm em tự đặt'], hint: 'Với Godot, đó có phải là một phương thức mới hợp lệ không?' },
          { id: 'def', label: 'Bản mặc định của lớp cha chạy, thả tay không có gì xảy ra', w: 5, any: ['mặc định', 'thân rỗng', 'rỗng', 'không làm gì', 'không có gì xảy ra', 'không phản ứng', 'bản của cha', 'của lớp cha', 'của cha', 'hàm cha', 'chẳng có gì', 'không hoạt động', 'không đánh', 'của class cha', 'hàm gốc', 'bản gốc', 'trống trơn'], hint: 'Khi thả tay, phương thức nào thật sự chạy?' } ],
          model: 'Không báo lỗi, vì đó chỉ là một phương thức mới. Khi thả tay, bản mặc định rỗng của lớp cha chạy nên không có gì xảy ra. Phải có kiểm thử mới phát hiện được.' },
      ] },
    { id: 'tpl-v6', level: 'tinh-huong', s: 'pong', q: 'Bóng bàn cũng có `PingpongPointer`, và một phần code khá giống `PoolPointer`. Sao em không cho nó kế thừa `PoolPointer`?',
      points: [
        { id: 'diff', label: 'Khung khác: chuột chỉ cần di, không có nhấn giữ và thả', w: 5, any: ['khung khác', 'khác khung', 'quy trình khác', 'khác quy trình', 'trình tự khác', 'luồng khác', 'không cùng khung', 'không cùng quy trình', 'không có bước', 'không nhấn', 'không cần nhấn', 'không cần giữ', 'không cần bấm', 'không phải nhấn', 'chạy theo chuột', 'theo chuột', 'di chuột', 'rê chuột', 'luồng + khác nhau', 'quy trình + khác nhau', 'đi theo con trỏ', 'theo con trỏ', 'không bấm', 'đâu có nhấn', 'không có nhấn', 'di chuyển chuột', 'thao tác khác', 'chỉ rê', 'chỉ di', 'chỉ cần di', 'cách điều khiển khác', 'các bước khác', 'không giống về', 'liên tục', 'bám theo', 'không có thao tác', 'không có khoảnh khắc', 'kiểu tương tác'], hint: 'Chuột điều khiển vợt có cần nhấn không?' },
        { id: 'cost', label: 'Ép kế thừa thì phải viết đè khung hoặc bỏ trống hook', w: 3, any: ['ghi đè cả', 'viết đè', 'ghi đè _gui_input', 'ghi đè khung', 'ghi đè lại', 'phá khung', 'phá vỡ', 'gượng', 'ép', 'thừa hook', 'hook thừa', 'liskov', 'lsp', 'vô nghĩa', 'không dùng tới', 'không dùng đến', 'bỏ trống', 'viết lại từ đầu', 'bỏ gần hết', 'viết lại gần hết', 'viết lại _gui_input', 'chẳng còn ý nghĩa', 'không còn ý nghĩa', 'bắt nó kế thừa', 'bỏ hết', 'ghi đè hết', 'ghi đè gần hết', 'override hết', 'override gần hết', 'phải viết lại', 'khiên cưỡng', 'không xài', 'ghi đè luôn'], hint: 'Nếu vẫn kế thừa, `_gui_input()` có dùng lại được không?' },
        { id: 'alt', label: 'Phần giống ít; nếu cần thì tách hàm dùng chung', w: 2, any: ['hàm dùng chung', 'hàm chung', 'helper', 'tách phần chung', 'tách phần giống', 'tách hàm', 'composition', 'trùng ít', 'giống ít', 'ít dòng', 'vài dòng', 'chấp nhận', 'tiện ích', 'hàm phụ', 'tách + hàm', 'gom + hàm', 'class phụ', 'để vậy', 'chục dòng', 'rút ra', 'hàm static', 'cả hai cùng gọi'], hint: 'Vậy đoạn code giống nhau thì xử lý thế nào?' },
      ],
      wrong: [{ any: ['nên kế thừa vì giống', 'nên kế thừa để dùng lại', 'phải kế thừa mới đúng'], fix: 'Giống vài dòng chưa đủ để kế thừa. Template Method cần **cùng trình tự**, mà ở đây trình tự khác.' }],
      model: 'Vì hai khung khác nhau. Ở bida, con trỏ phải nhấn, giữ, kéo rồi thả, và thả là lúc hành động. Ở bóng bàn, vợt chạy theo chuột, không cần nhấn giữ, và thả ngón tay thì vợt đứng yên tại chỗ. Nếu ép kế thừa, em phải ghi đè cả _gui_input, tức là bỏ chính cái khung muốn dùng lại. Phần giống nhau chỉ là vài dòng lọc sự kiện giả lập và chỉ số ngón tay; nếu muốn gọn hơn thì tách thành hàm dùng chung.',
      memo: 'Cùng trình tự mới kế thừa, giống vài dòng thì chưa.',
      follow: [
        { q: 'Vậy khi nào em biết Template Method không còn hợp nữa?', points: [
          { id: 'order', label: 'Khi biến thể cần thứ tự khác', w: 5, any: ['thứ tự khác', 'khác thứ tự', 'đổi thứ tự', 'trình tự khác', 'khác trình tự', 'ghi đè khung', 'viết đè khung', 'khung khác', 'thêm bước', 'không theo trình tự', 'không còn đi theo', 'bỏ bước', 'chen bước', 'override + khung', 'đổi trình tự', 'thứ tự + khác', 'thứ tự + đổi', 'trình tự + đổi', 'các bước + khác', 'phá khung', 'sửa khung', 'không khớp khung'], hint: 'Class con bắt đầu muốn đổi điều gì?' },
          { id: 'run', label: 'Hoặc cần đổi cách làm lúc chạy, khi đó dùng Strategy', w: 5, any: ['lúc chạy', 'runtime', 'strategy', 'đang chạy', 'composition'], hint: 'Pattern nào thay thế?' } ],
          model: 'Khi biến thể cần thứ tự khác hoặc phải viết đè cả khung. Hoặc khi cần đổi cách làm lúc chạy, lúc đó Strategy hợp hơn.' },
      ] },
    { id: 'tpl-v7', level: 'phan-bien', kind: 'bay', q: 'Class cha `PoolPointer` không khai báo abstract, bước nào cũng có sẵn mặc định, vùng kéo trên bàn còn dùng thẳng nó. Vậy nó đâu phải AbstractClass, sao em gọi là Template Method?',
      points: [
        { id: 'role', label: 'AbstractClass là vai trò, không phải từ khóa', w: 3, any: ['vai trò', 'từ khóa', 'keyword', 'ý định', 'intent', 'mục đích của pattern', 'bản chất', 'biến thể', 'không nhất thiết', 'cú pháp', 'chỉ là tên', 'tên gọi', 'cách cài', 'nhiệm vụ'], hint: 'Pattern được nhận ra nhờ từ khóa hay nhờ trách nhiệm của class?' },
        { id: 'skel', label: 'Class cha giữ thứ tự và gọi hook mà class con viết lại', w: 4, any: ['giữ khung', 'giữ thứ tự', 'giữ trình tự', 'giữ bộ khung', 'gọi hook', 'gọi các hook', 'gọi _pressed', 'gọi xuống', 'cha gọi', 'khung + ghi đè', 'thứ tự + ghi đè', 'khung + lớp con', 'khung + class con', 'hollywood', 'nắm trình tự', 'điều khiển luồng', 'cha điều khiển', 'gọi hàm của class con', 'gọi hàm của lớp con', 'cha + gọi', 'điều phối', 'nắm khung', 'nắm luồng', 'khung + gọi', 'trình tự + gọi', 'thứ tự + gọi', 'dẫn dắt', 'poolpointer + gọi', 'poolpointer + kêu'], hint: 'Điều gì vẫn đúng giữa `PoolPointer` và `PoolPowerBar`?' },
        { id: 'def', label: 'Bước nào cũng là hook có sẵn mặc định, nên dùng thẳng class cha được', w: 3, any: ['mặc định', 'default', 'thân rỗng', 'hook rỗng', 'có thân', 'có sẵn thân', 'signal', 'tín hiệu', 'không có bước bắt buộc', 'có sẵn', 'bỏ trống', 'rỗng', 'tùy chọn', 'pass', 'thân chỉ có', 'muốn viết hàm nào', 'không hàm nào bắt buộc'], hint: 'Vì sao dùng thẳng được mà không lỗi?' },
      ],
      wrong: [{ any: ['nói đúng không phải template method', 'nói đúng đây không phải template method', 'không phải template method + thầy nói đúng', 'dạ đúng là không phải template method', 'chỉ là kế thừa bình thường thôi'], fix: 'Đừng nhượng bộ quá nhanh. Điểm quyết định là lớp cha giữ khung và gọi hook của lớp con. Từ khóa abstract chỉ là cách cài.' }],
      model: 'Thưa thầy, AbstractClass là tên một vai trò, không phải từ khóa bắt buộc. Vai trò đó là giữ thứ tự và gọi các bước mà class con viết lại. PoolPointer làm đúng như vậy: nó giữ thứ tự nhấn, kéo, thả, còn thanh lực và ô điểm xoáy viết lại các hook. Nó không khai báo abstract vì bước nào cũng là hook có sẵn mặc định, không bước nào bắt buộc. Nhờ thế vùng kéo trên bàn dùng thẳng nó được. Em xem đây là khác biệt nhỏ so với hình trong sách.',
      memo: 'Nhìn ai giữ khung, đừng nhìn từ khóa.',
      follow: [
        { q: 'Vùng kéo trên bàn (`aim_pad`) không viết lại hook nào. Vậy kéo trên bàn bida thì gậy xoay bằng cách nào? Đó còn là Template Method không?', points: [
          { id: 'sig', label: 'PoolScreen nghe signal của aim_pad', w: 6, any: ['signal', 'tín hiệu', 'connect', 'đăng ký', 'pointer_dragged', 'lắng nghe', 'nghe', 'emit', 'phát ra', 'poolscreen + nhận'], hint: 'Khung làm gì ngay sau khi gọi mỗi hook?' },
          { id: 'obs', label: 'Chỗ đó là Observer, dùng cạnh Template Method', w: 4, any: ['observer', 'hai pattern', 'kết hợp', 'song song', 'cả hai'], hint: 'Phát signal cho bên đăng ký là pattern nào?' } ],
          model: 'Sau mỗi hook, khung phát một signal. PoolScreen đăng ký nghe pointer_dragged của aim_pad rồi xoay gậy. Riêng chỗ đó là Observer, dùng kết hợp với Template Method trong cùng class.' },
        { miss: 'def', q: 'GDScript bản mới có `@abstract`. Sao nhóm không dùng cho `PoolPointer`?', points: [
          { id: 'inst', label: 'Vì aim_pad cần tạo đối tượng PoolPointer trực tiếp', w: 6, any: ['aim_pad', 'vùng ngắm', 'dùng thẳng', 'dùng trực tiếp', 'tạo trực tiếp', 'tạo đối tượng', 'instantiate', 'không new', 'tạo object', 'không tạo được', 'không gắn được', 'new được', 'gắn thẳng'], hint: 'Class trừu tượng có gắn thẳng vào node được không?' },
          { id: 'opt', label: 'Các bước đều tùy chọn, PoolSpinPicker chỉ cần ba', w: 4, any: ['tùy chọn', 'không bắt buộc', 'mặc định', 'hook', 'chỉ cần ba', 'ba hook', 'không cần viết hết', 'bỏ trống', 'ba hàm', 'hàm nào cũng có sẵn', 'không bước nào bắt buộc', 'không phải viết hết', 'có cũng được'], hint: 'Class con nào cũng cần đủ năm bước không?' } ],
          model: 'Vì vùng ngắm aim_pad dùng trực tiếp PoolPointer, mà gắn script trừu tượng vào node thì Godot báo lỗi và bỏ script đó. Hơn nữa các bước đều tùy chọn: PoolSpinPicker chỉ ghi đè ba hook.' },
      ] },
    { id: 'tpl-v8', level: 'phan-bien', s: 'take', q: 'Em nói class cha giữ khung cố định. Nhưng GDScript không có `final`, tôi viết đè `_let_go()` trong `PoolPowerBar` là phá được. Vậy “cố định” ở chỗ nào?',
      points: [
        { id: 'admit', label: 'Thừa nhận: ngôn ngữ không khóa được', w: 4, any: ['đúng là', 'thừa nhận', 'thầy nói đúng', 'cô nói đúng', 'không khóa', 'không ngăn', 'không chặn', 'không cấm', 'hạn chế', 'đồng ý', 'không bảo vệ', 'có rủi ro', 'không có gì chặn', 'không có gì ngăn', 'không khóa được', 'công nhận', 'em nhận', 'điểm yếu', 'nhược điểm', 'không cản', 'thầy đúng', 'được thật', 'không cấm được', 'không có cơ chế', 'xin nhận', 'chịu'], hint: 'Nên phủ nhận hay thừa nhận trước?' },
        { id: 'conv', label: 'Khung được giữ bằng quy ước và chú thích', w: 3, any: ['quy ước', 'chú thích', 'ghi chú', 'comment', 'convention', 'tài liệu', 'thỏa thuận', 'gạch dưới + nội bộ', 'theo thiết kế', 'thống nhất', 'ghi rõ', 'tự giác'], hint: 'Người viết class con biết được phép ghi đè gì nhờ đâu?' },
        { id: 'guard', label: 'Kiểm thử và review phát hiện khi khung bị phá', w: 3, any: ['kiểm thử', 'test', 'review', 'pool_touch_test', 'pool_prototype_test', 'kiểm tra tự động', 'kịch bản', 'giả lập + kéo', 'chạy thử', 'trên ci'], hint: 'Nếu ai đó lỡ ghi đè thì điều gì sẽ phát hiện?' },
      ],
      wrong: [{ any: ['gdscript có final', 'dùng final trong gdscript', 'nhóm đã khai báo final', 'phương thức này là final', 'godot tự báo lỗi', 'godot sẽ báo lỗi'], fix: 'GDScript không có `final`, và viết đè `_let_go()` không bị báo lỗi. Hãy thừa nhận rồi nói cách giảm rủi ro.' }],
      model: 'Đúng là GDScript không khóa được phương thức khung, báo cáo của nhóm có ghi hạn chế này. Trong Java em sẽ khai báo final. Ở đây khung được giữ bằng quy ước: chú thích trong PoolPointer ghi rõ phần nào dành cho lớp con ghi đè, và hiện hai lớp con chỉ ghi đè hook. Lớp bảo vệ thứ hai là kiểm thử: pool_touch_test và pool_prototype_test kéo, thả, hủy thao tác thật trên thanh lực, nên nếu khung bị phá thì khả năng cao sẽ có kiểm thử báo hỏng.',
      memo: 'Java có final, GDScript có quy ước và kiểm thử.',
      follow: [
        { q: 'Nói cụ thể: nếu tôi viết đè `_let_go()` mà quên dòng `holder = NONE` thì người chơi thấy gì?', points: [
          { id: 'stuck', label: 'Vùng đó vẫn bị coi là đang giữ', w: 5, any: ['đang giữ', 'bị giữ', 'còn giữ', 'vẫn giữ', 'holder', 'bị kẹt', 'kẹt', 'giá trị cũ', 'bị đơ', 'đang cầm', 'không được xóa', 'chưa xóa', 'vẫn còn ngón', 'vẫn nhớ', 'chưa nhả', 'không nhả', 'bị treo', 'vẫn còn'], hint: '`holder` lúc này có giá trị gì?' },
          { id: 'next', label: 'Lần nhấn sau không được nhận, cho tới khi cancel() chạy', w: 5, any: ['không nhận', 'không được nhận', 'nhấn sau', 'lần sau', 'không phản hồi', 'không bấm được', 'không kéo được', 'cancel', 'bị bỏ qua', 'không ăn', 'lờ đi', 'bấm lại', 'không dùng được', 'nhấn lại', 'nhấn mới', 'không phản ứng', 'không có tác dụng', 'không được nữa', 'bấm không', 'kéo không', 'không đánh được'], hint: 'Điều kiện để gọi `_take()` là gì?' } ],
          model: 'holder vẫn giữ chỉ số cũ nên thanh lực bị coi là đang giữ. Nếu kéo quá ngắn, chưa thành cú đánh, thì lần nhấn sau không được nhận vì _gui_input đòi holder phải là NONE. Còn sau một cú đánh thật, hết lượt nên enabled thành false và tự gọi cancel, lỗi tự hết. Vì vậy lỗi này lúc có lúc không, càng khó tìm.' },
        { q: 'Nếu muốn class con không thể đụng vào khung, em thiết kế lại thế nào?', points: [
          { id: 'comp', label: 'Chuyển sang composition: khung giữ một đối tượng phản ứng', w: 6, any: ['composition', 'strategy', 'giữ một đối tượng', 'đối tượng riêng', 'tách phản ứng', 'signal', 'callable', 'truyền vào', 'has-a', 'bỏ kế thừa', 'không kế thừa', 'thay kế thừa', 'object riêng', 'callback', 'đưa vào'], hint: 'Nếu không kế thừa thì phản ứng được đưa vào bằng cách nào?' },
          { id: 'trade', label: 'Đổi lại nhiều đối tượng hơn, phức tạp hơn', w: 4, any: ['phức tạp', 'thêm class', 'nhiều class', 'nhiều đối tượng', 'thêm đối tượng', 'đánh đổi', 'chưa cần', 'không đáng', 'rườm rà', 'code nhiều hơn', 'nhiều code', 'chưa đáng', 'tạo thêm', 'nhiều file', 'thêm interface', 'nhiều object', 'cồng kềnh', 'rối hơn', 'tốn công', 'dài hơn'], hint: 'Cái giá là gì?' } ],
          model: 'Em dùng composition: PoolPointer giữ một đối tượng phản ứng, hoặc chỉ phát signal như aim_pad đang làm. Khi đó không có lớp con nào chạm vào khung. Đổi lại có thêm đối tượng và phức tạp hơn.' },
      ] },
  ],

  cheat: {
    say: 'Ba vùng thao tác của bida có cùng trình tự nhấn, kéo, thả. `PoolPointer` giữ trình tự và xử lý chuột, cảm ứng; `PoolPowerBar` và `PoolSpinPicker` chỉ ghi đè hook để phản ứng.',
    keys: ['`_take()` → `_accepts()` → `_pressed()`', '`_move()` → `_dragged()`; `_let_go()` → `_released()` → `shot_asked`', '`cancel()` → `_cancelled()`: bị hủy thì không đánh', 'Ví dụ hai: `SceneTreeTest._main()` gọi `run_tests()`'],
    admit: 'GDScript không có `final` nên khung giữ bằng quy ước và kiểm thử; `power_changed` trong báo cáo nay đã bị xóa.',
    trap: '“`PoolPointer` không abstract thì đâu phải Template Method?” → AbstractClass là vai trò: class nào giữ khung và gọi hook.',
  },
};
