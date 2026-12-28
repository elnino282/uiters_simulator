const S = 'game/scripts/';
const ROOT = S + 'gameplay/gameplay_root.gd';
const DETECTOR = S + 'interaction/interaction_detector.gd';
const QUEST = S + 'quest/quest_tracker.gd';
const RUNNER = S + 'dialogue/dialogue_runner.gd';
const MODES = S + 'gameplay/mode_controller.gd';
const BOX = S + 'ui/dialogue_box.gd';

export default {
  id: 'mediator',
  name: 'Mediator',
  group: 'Behavioral',
  level: 'Đã áp dụng',
  report: '7.2.4',
  where: 'Điều phối một lần nói chuyện với NPC',
  one: 'Gom luật phối hợp của một nhóm đối tượng vào một đối tượng trung gian, để các đối tượng đó không phải gọi thẳng nhau.',
  ask: 'Một việc cần nhiều đối tượng cùng phối hợp. Ai biết bước tiếp theo là gì?',

  snippets: {
    doc: { file: ROOT, start: 3, end: 4, has: 'Composition root / mediator', title: 'GameplayRoot: chú thích đầu lớp' },
    wire: { file: ROOT, start: 73, end: 84, has: 'dialogue.line_started.connect', title: 'GameplayRoot._ready(): nối các signal' },
    bind: { file: ROOT, start: 92, end: 104, has: 'func bind_level', title: 'GameplayRoot.bind_level(): gắn với màn chơi mới' },
    card: { file: ROOT, start: 159, end: 166, has: 'The card step allows', title: 'GameplayRoot.allow_student_activity(): một luật nằm trong bộ điều phối' },
    request: { file: ROOT, start: 184, end: 200, has: 'func _on_interaction_requested', title: 'GameplayRoot._on_interaction_requested(): chọn lời thoại' },
    talk: { file: ROOT, start: 204, end: 212, has: 'func _talk', title: 'GameplayRoot._talk(): mở hội thoại' },
    finished: { file: ROOT, start: 255, end: 268, has: 'func _on_dialogue_finished', title: 'GameplayRoot._on_dialogue_finished(): kết thúc hội thoại' },
    updated: { file: ROOT, start: 271, end: 280, has: 'A step with a follow_up is done', title: 'GameplayRoot._on_quest_updated(): cho người kế tiếp nói' },
    mode: { file: ROOT, start: 329, end: 343, has: 'func _on_mode_changed', title: 'GameplayRoot._on_mode_changed(): áp chế độ lên các hệ thống' },
    colleague: { file: DETECTOR, start: 52, end: 58, has: 'Emits interaction_requested', title: 'InteractionDetector: báo tin rồi thôi' },
    hold: { file: S + 'gameplay/level_links.gd', start: 35, end: 38, has: 'A view that says when it opens', title: 'LevelLinks.hold_while_open(): giữ chế độ khi một màn hình mở' },
    box: { file: BOX, start: 157, end: 162, has: 'if _typing', title: 'DialogueBox: gọi thẳng DialogueRunner' },
  },

  stage1: {
    problem: {
      story: 'Form đăng ký học phần có ô chọn môn, danh sách lớp và nút Đăng ký. Chọn môn thì nạp danh sách lớp và khóa nút. Chọn lớp còn chỗ thì mở nút. Mỗi thành phần tự gọi các thành phần kia. Tuần sau thêm ô “lọc theo buổi”, và gần như file nào cũng phải sửa.',
      pains: [
        'Luật nằm rải rác. Muốn biết khi nào nút mở, bạn phải đọc mọi class.',
        'Càng nhiều class thì càng rối. Ở đây mới có ba class nên còn ít đường nối. Nếu class nào cũng nối với mọi class khác, ba class có 3 đường, mười class đã có 45 đường.',
        'Không mang riêng ô chọn môn sang màn hình khác được. Nó kéo theo danh sách lớp, rồi danh sách lớp kéo theo nút.',
      ],
      before: `class SubjectBox {
  ClassList classes; RegisterButton button;

  void pick(String subject) {
    classes.load(subject);     // biết danh sách lớp
    button.disable();          // biết luôn cả nút
  }
}
class ClassList {
  RegisterButton button;       // lại biết nút

  void pick(String id) {
    if (hasSeat(id)) button.enable();
  }
}`,
    },
    idea: [
      'Tìm đúng chỗ rối. Đó là **luật phối hợp**: khi A thay đổi thì B và C phải làm gì.',
      'Đưa các luật đó vào một object riêng đứng giữa. Object này gọi là Mediator, nghĩa là người trung gian.',
      'Mỗi thành phần gọi là Colleague, nghĩa là đồng nghiệp. Nó chỉ báo: “tôi vừa thay đổi”. Nó không biết ai sẽ phản ứng.',
      'Mediator nghe tin rồi quyết định ai làm gì tiếp theo. Trước đây các đường nối đan chéo như tấm lưới. Giờ chúng thành hình sao, Mediator ở giữa.',
    ],
    analogy: {
      text: 'Máy bay sắp hạ cánh không tự thương lượng với nhau xem ai xuống trước. Phi công nào cũng chỉ nói chuyện với đài kiểm soát không lưu, và đài quyết định thứ tự cho tất cả.',
      map: [['Đài kiểm soát', 'ConcreteMediator'], ['Tần số và cách gọi đài', 'interface Mediator'], ['Từng máy bay', 'Colleague'], ['“Xin phép hạ cánh”', 'Colleague báo cho Mediator']],
    },
    after: `interface FormMediator { void changed(Object sender); }

class SubjectBox {                         // Colleague
  private final FormMediator form; String value;
  SubjectBox(FormMediator f) { form = f; }
  void pick(String s) { value = s; form.changed(this); }
}
// ClassList viết tương tự: pick(id) cũng chỉ gọi form.changed(this)

class RegisterForm implements FormMediator {   // ConcreteMediator
  final SubjectBox subjects = new SubjectBox(this);
  final ClassList classes = new ClassList(this);
  final RegisterButton button = new RegisterButton();

  public void changed(Object sender) {     // mọi luật ở đây
    if (sender == subjects) {
      classes.load(subjects.value); button.disable();
    } else if (sender == classes && classes.hasSeat()) {
      button.enable();
    }
  }
}`,
    afterNote: '`SubjectBox` không còn nhắc tới `ClassList` hay `RegisterButton`. Nó chỉ biết `FormMediator`, nên đem sang màn hình khác vẫn dùng được. Muốn đổi luật thì chỉ sửa `changed()`.',
    uml: {
      nodes: [
        { id: 'm', kind: 'interface', role: 'Mediator', name: 'FormMediator', members: ['+ changed(sender)'], x: 1, y: 0, tip: 'Quy định cách báo tin: gọi `changed()`. Nếu chỉ có một mediator và không cần thay, có thể bỏ interface này.' },
        { id: 'cm', kind: 'class', role: 'ConcreteMediator', name: 'RegisterForm', members: ['- subjects', '- classes', '- button', '+ changed(sender)'], x: 1, y: 1, tip: 'Người đứng giữa. Nó biết mọi Colleague cụ thể và giữ toàn bộ luật phối hợp. Luật dồn hết về đây nên class này dễ phình to.' },
        { id: 'a', kind: 'class', role: 'Colleague', name: 'SubjectBox', members: ['- form: FormMediator', '+ pick(subject)'], x: 0, y: 1, tip: 'Chỉ biết Mediator. Khi bạn chọn môn, nó gọi `form.changed(this)`: “tôi vừa đổi”.' },
        { id: 'b', kind: 'class', role: 'Colleague', name: 'ClassList', members: ['- form: FormMediator', '+ load(subject)', '+ pick(id)', '+ hasSeat()'], x: 2, y: 1, tip: 'Làm hai việc. Bạn chọn lớp thì `pick()` báo tin. Mediator gọi `load()` thì nó hiện danh sách mới.' },
        { id: 'c', kind: 'class', role: 'Colleague', name: 'RegisterButton', members: ['+ enable()', '+ disable()'], x: 1, y: 2, tip: 'Trong ví dụ này nút chỉ nhận lệnh mở hoặc khóa. Nó không báo tin nên không cần giữ Mediator.' },
      ],
      edges: [
        { from: 'cm', to: 'm', kind: 'realize', label: '', tip: '`RegisterForm` cài đặt `FormMediator`: nó viết ra việc phải làm khi có tin.' },
        { from: 'a', to: 'm', kind: 'assoc', label: 'báo tin', tip: '`SubjectBox` giữ tham chiếu tới Mediator để báo tin. Kiểu của tham chiếu là interface `FormMediator`.' },
        { from: 'b', to: 'm', kind: 'assoc', label: 'báo tin', tip: '`ClassList` cũng giữ tham chiếu kiểu `FormMediator` để báo tin.' },
        { from: 'cm', to: 'a', kind: 'compose', label: '', tip: 'Chiều ngược lại. `RegisterForm` tạo và giữ `SubjectBox`, để đọc xem bạn vừa chọn môn nào.' },
        { from: 'cm', to: 'b', kind: 'compose', label: '', tip: '`RegisterForm` giữ `ClassList` để gọi `load()` và `hasSeat()`.' },
        { from: 'cm', to: 'c', kind: 'compose', label: '', tip: '`RegisterForm` giữ nút để gọi `enable()` và `disable()`. Để ý: giữa ba Colleague không có mũi tên nào.' },
      ],
    },
    seq: {
      title: 'Chọn môn rồi chọn lớp',
      actors: [{ id: 'u', name: 'Sinh viên' }, { id: 's', name: 'SubjectBox' }, { id: 'f', name: 'RegisterForm' }, { id: 'l', name: 'ClassList' }, { id: 'b', name: 'RegisterButton' }],
      steps: [
        { from: 'u', to: 's', msg: 'pick("SE401")', text: 'Sinh viên chọn môn.' },
        { from: 's', to: 'f', msg: 'changed(this)', text: 'Ô chọn môn chỉ báo “tôi vừa đổi”. Nó không biết ai sẽ phản ứng.' },
        { from: 'f', to: 'l', msg: 'load("SE401")', text: 'Mediator áp dụng luật: đổi môn thì hiện danh sách lớp mới.' },
        { from: 'f', to: 'b', msg: 'disable()', text: 'Vẫn luật đó: chưa chọn lớp mới thì khóa nút.' },
        { from: 'u', to: 'l', msg: 'pick("SE401.P11")', text: 'Sinh viên chọn một lớp.' },
        { from: 'l', to: 'f', msg: 'changed(this)', text: 'Danh sách lớp cũng chỉ báo tin. Nó không gọi nút.' },
        { from: 'f', to: 'l', msg: 'hasSeat()', text: 'Mediator hỏi lại: lớp này còn chỗ không? Vậy lời gọi đi theo cả hai chiều.' },
        { from: 'f', to: 'b', msg: 'enable()', text: 'Còn chỗ thì mở nút. Mediator quyết định việc này, không phải danh sách lớp.' },
      ],
    },
    principles: [
      ['Loose coupling', 'Các Colleague không biết nhau, nên sửa hoặc dùng lại từng cái mà không kéo theo cái khác.'],
      ['Single Responsibility', 'Colleague lo việc của mình, Mediator lo việc phối hợp.'],
      ['Open/Closed', 'Đổi cách phối hợp bằng một mediator khác, Colleague giữ nguyên. Thêm luật vào mediator cũ thì vẫn là sửa.'],
      ['Tập trung điều khiển', 'Câu hỏi “khi A đổi thì chuyện gì xảy ra” có một chỗ để đọc câu trả lời.'],
    ],
    pros: ['Các Colleague không phải biết nhau. Đường nối từ tấm lưới thành hình sao.', 'Luật phối hợp ở một nơi, dễ đọc và dễ sửa.', 'Mỗi Colleague dùng lại và kiểm thử riêng được.'],
    cons: ['Mediator dễ phình thành **God object**: một class ôm quá nhiều việc.', 'Mediator phụ thuộc vào mọi Colleague. Lỗi ở đây ảnh hưởng cả nhóm.', 'Số luật không giảm. Chúng chỉ được gom về một chỗ.'],
    avoid: 'Chỉ có hai, ba object với vài luật ít thay đổi: gọi thẳng nhau dễ đọc hơn. Form ở bài này nhỏ là để dễ học. Chỉ cần báo tin một chiều: dùng Observer.',
    recall: [
      ['Trong câu chuyện, Nam cần biết những gì? Còn Hà cần biết những gì?', 'Nam chỉ cần biết báo tin cho Hà. Hà biết cả ba người và nhớ mọi quy tắc. Trong pattern, Nam là Colleague, Hà là Mediator.'],
      ['Dùng Mediator rồi thì số quy tắc có ít đi không?', 'Không. Quy tắc vẫn từng ấy, chỉ được gom từ nhiều class về một class. Nhờ vậy dễ tìm và dễ sửa hơn. Đổi lại, class đó dễ phình to.'],
    ],
    feynman: {
      q: 'Giải thích Mediator cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng bàn đăng ký hay sân bay). Nói rõ: những ai cần phối hợp, ai đứng giữa, và họ không còn phải làm gì với nhau.',
      points: [
        { id: 'many', label: 'Có nhiều bên cần phối hợp', w: 3, any: ['nhiều người', 'nhiều bên', 'nhiều bộ phận', 'nhiều nhóm', 'mọi người', 'các bên', 'các bộ phận', 'các thành viên', 'phối hợp', 'từng người', 'ai cũng', 'ban nhạc'], hint: 'Kể tên vài bên cùng tham gia một việc.' },
        { id: 'hub', label: 'Có một người ở giữa nhận tin và quyết định', w: 4, any: ['điều phối', 'ở giữa', 'đứng giữa', 'trung gian', 'trung tâm', 'quyết định', 'phân công', 'chỉ đạo', 'đầu mối', 'trưởng nhóm', 'nhóm trưởng'], hint: 'Ai nhận tin và nói mọi người làm gì tiếp?' },
        { id: 'loose', label: 'Các bên không liên hệ trực tiếp với nhau', w: 3, any: ['không gọi nhau', 'không liên hệ', 'không liên lạc', 'không cần biết', 'không phải biết', 'không biết nhau', 'không nói chuyện trực tiếp', 'không hỏi nhau', 'chỉ báo', 'chỉ cần báo', 'chỉ nói với', 'không trực tiếp', 'không phải gọi', 'không cần gọi', 'thay vì gọi'], hint: 'Các bên còn phải gọi thẳng nhau không?' },
      ],
      model: 'Trong một đám cưới có ban nhạc, nhà bếp và người quay phim. Họ không gọi nhau mà chỉ báo cho người điều phối. Khi cô dâu tới, lễ tân báo một câu, người điều phối quyết định: nhạc nổi lên, bếp chờ thêm mười phút. Đổi kế hoạch thì chỉ cần nói với người đó.',
    },
    cite: [
      { hf: 622, key: 'centralize complex communications', note: 'mục đích của Mediator' },
      { hf: 623, key: 'decoupling them from the system', note: 'lợi ích: dễ dùng lại' },
      { hf: 623, key: 'coordinate related GUI components', note: 'hay dùng cho giao diện' },
      { hf: 623, key: 'overly complex', note: 'nhược điểm: mediator phình to' },
      { hf: 51, key: 'one-to-many relationship', note: 'so với Observer' },
      { hf: 264, key: 'makes the subsystem easier to use', note: 'so với Facade' },
    ],
  },

  stage2: {
    image: { file: 'dialogue.webp', alt: 'Người chơi nói chuyện với bảo vệ ở cổng A, hộp thoại và chân dung hiện ở dưới', cap: 'Một lần nói chuyện: hộp thoại và chân dung hiện, thẻ nhiệm vụ ẩn, nhân vật đứng yên. `GameplayRoot` phối hợp các việc này.' },
    feature: 'Người chơi đứng cạnh NPC và nhấn E. Game phải chọn lời thoại theo nhiệm vụ, mở hộp thoại, khóa di chuyển, ẩn thẻ nhiệm vụ, cho hai người quay mặt vào nhau. Nói xong thì trả điều khiển và ghi nhận để nhiệm vụ tiến lên.',
    why: 'Các việc này thuộc nhiều hệ thống: dò tương tác, nhiệm vụ, hội thoại, chế độ, nhân vật, giao diện. Luật phối hợp không của riêng hệ thống nào và **phải đúng thứ tự**. Nhóm đặt nó vào `GameplayRoot`, còn các hệ thống báo tin bằng signal.',
    roles: [
      { role: 'ConcreteMediator', cls: 'GameplayRoot', file: ROOT, duty: 'Nghe signal, hỏi thêm các phần khác, rồi quyết định bước tiếp theo.' },
      { role: 'Colleague', cls: 'InteractionDetector', file: DETECTOR, duty: 'Tìm thứ ở gần người chơi. Người chơi nhấn E thì phát `interaction_requested`.' },
      { role: 'Colleague', cls: 'Interactable', file: S + 'interaction/interactable.gd', duty: 'Phần gắn vào NPC, biển báo hay cửa để nhấn E được. Nhận `interact()` rồi báo cho NPC mang nó.' },
      { role: 'Colleague', cls: 'QuestTracker', file: QUEST, duty: 'Giữ luật nhiệm vụ. Cho biết ai có lời thoại nhiệm vụ. Nhận tin người chơi vừa làm gì.' },
      { role: 'Colleague', cls: 'DialogueRunner', file: RUNNER, duty: 'Chạy từng câu thoại. Hết thì phát `finished`.' },
      { role: 'Colleague', cls: 'ModeController', file: MODES, duty: 'Nhớ người chơi đang đi lại, nói chuyện hay xem bản đồ. Đổi thì phát `mode_changed`.' },
      { role: 'Colleague', cls: 'Player', file: S + 'player/player.gd', duty: 'Nhân vật của người chơi. Được yêu cầu thì đứng yên, đi lại được, hoặc quay mặt.' },
      { role: 'Colleague', cls: 'DialogueBox', file: BOX, duty: 'Hiện câu thoại và ảnh chân dung.' },
      { role: 'Colleague', cls: 'QuestHud', file: S + 'ui/quest_hud.gd', duty: 'Hiện thẻ nhiệm vụ. Bị ẩn khi người chơi đang bận, ví dụ đang nói chuyện.' },
    ],
    uml: {
      nodes: [
        { id: 'root', kind: 'class', role: 'ConcreteMediator', name: 'GameplayRoot', file: ROOT, members: ['- _on_interaction_requested()', '- _talk()', '- _on_dialogue_finished()', '- _on_mode_changed()'], x: 1, y: 1, tip: 'Người đứng giữa. Game không có interface Mediator, vì chưa cần thay class này bằng class điều phối khác.' },
        { id: 'det', kind: 'class', role: 'Colleague', name: 'InteractionDetector', file: DETECTOR, members: ['interaction_requested', 'focus_changed', '+ enabled'], x: 0, y: 0, tip: 'Hai mục đầu là signal, tức là chuông báo. Class này không nhắc tới `GameplayRoot` ở đâu cả.' },
        { id: 'q', kind: 'class', role: 'Colleague', name: 'QuestTracker', file: QUEST, members: ['quest_updated', '+ dialogue_for()', '+ record_event()'], x: 1, y: 0, tip: 'Cho biết ai có lời thoại nhiệm vụ, và nhận tin người chơi vừa làm gì. Luật nhiệm vụ nằm ở đây, không ở Mediator.' },
        { id: 'r', kind: 'class', role: 'Colleague', name: 'DialogueRunner', file: RUNNER, members: ['finished', '+ start()', '+ advance()'], x: 2, y: 0, tip: 'Chỉ chạy lời thoại. Nó không có node và không vẽ gì. `finished` là signal báo đã nói xong.' },
        { id: 'i', kind: 'class', role: 'Colleague', name: 'Interactable', file: S + 'interaction/interactable.gd', members: ['+ current_dialogue()', '+ interact()', '+ finish_interaction()'], x: 0, y: 2, tip: 'Gắn vào NPC, biển báo, cửa. `interact()` phát signal `interacted`. NPC nghe được thì tự quay mặt lại.' },
        { id: 'mo', kind: 'class', role: 'Colleague', name: 'ModeController', file: MODES, members: ['mode_changed', '+ request()', '+ release()'], x: 1, y: 2, tip: 'Mỗi lúc chỉ có một chế độ, ví dụ đi lại hoặc nói chuyện. Nó không biết ai bị khóa khi chế độ đổi.' },
        { id: 'box', kind: 'class', role: 'Colleague', name: 'DialogueBox', file: BOX, members: ['+ bind()', '+ set_portrait()'], x: 2, y: 2, tip: 'Nó giữ sẵn `DialogueRunner`, nhận được qua `bind()`. Vì vậy có một đường nối thẳng, không qua Mediator.' },
      ],
      edges: [
        { from: 'root', to: 'det', kind: 'assoc', label: '', tip: '`GameplayRoot` nghe signal của bộ dò, và bật, tắt nó qua `enabled`. Chiều ngược lại chỉ có signal, không có tham chiếu.' },
        { from: 'root', to: 'q', kind: 'compose', label: '', tip: '`GameplayRoot` tự tạo `QuestTracker` trong `_ready()`, hàm chạy lúc khởi động.' },
        { from: 'root', to: 'r', kind: 'compose', label: '', tip: '`GameplayRoot` tự tạo `DialogueRunner` ngay ở dòng khai báo biến.' },
        { from: 'root', to: 'i', kind: 'assoc', label: '', tip: '`GameplayRoot` nhớ ai đang nói chuyện với người chơi, trong biến `_active_target`.' },
        { from: 'root', to: 'mo', kind: 'compose', label: '', tip: '`GameplayRoot` tự tạo `ModeController`. Chế độ đổi thì nó bảo các phần khác làm theo.' },
        { from: 'root', to: 'box', kind: 'assoc', label: '', tip: '`GameplayRoot` giữ hộp thoại qua một biến `@export`, tức là biến được gắn sẵn trong scene.' },
        { from: 'box', to: 'r', kind: 'assoc', label: 'advance()', tip: 'Ngoại lệ cần nhớ: muốn sang câu kế, hộp thoại gọi thẳng `DialogueRunner`.' },
      ],
    },
    seq: {
      title: 'Một lần nói chuyện với NPC',
      actors: [{ id: 'd', name: 'InteractionDetector' }, { id: 'g', name: 'GameplayRoot' }, { id: 'q', name: 'QuestTracker' }, { id: 'r', name: 'DialogueRunner' }, { id: 'm', name: 'ModeController' }],
      steps: [
        { from: 'd', to: 'g', msg: 'interaction_requested(target)', text: 'Người chơi nhấn E. Bộ dò chỉ phát signal. Nó không biết ai đang nghe.', code: { s: 'colleague', a: 57, b: 57 } },
        { from: 'g', to: 'q', msg: 'dialogue_for(subject)', text: 'Mediator hỏi: nhiệm vụ có lời thoại riêng cho người này không? Không có thì dùng lời thoại thường ngày của `target`, người đang đứng gần.', code: { s: 'request', a: 187, b: 191 } },
        { from: 'g', to: 'r', msg: 'start(lines, subject)', text: 'Bắt đầu nói. Nếu đang có cuộc nói chuyện khác thì `start()` trả về `false`, và mọi việc dừng ở đây.', code: { s: 'talk', a: 205, b: 206 } },
        { from: 'g', to: 'm', msg: 'request(DIALOGUE)', text: 'Xin chuyển sang chế độ nói chuyện. `request()` phát `mode_changed` ngay bên trong nó, nên bước kế tiếp trên sơ đồ chạy trước. Bước đó xong, `_talk()` mới cho hai người quay mặt vào nhau.', code: { s: 'talk', a: 209, b: 212 } },
        { from: 'm', to: 'g', msg: 'mode_changed(DIALOGUE)', text: 'Nghe tin này, Mediator ẩn thẻ nhiệm vụ, khóa nhân vật, tắt bộ dò và tắt chỉ đường.', code: { s: 'mode', a: 330, b: 342 } },
        { from: 'r', to: 'g', msg: 'finished(subject_id)', text: 'Hết câu cuối, DialogueRunner báo đã xong. Nó không biết có nhiệm vụ nào đang chờ.' },
        { from: 'g', to: 'm', msg: 'release(DIALOGUE)', text: 'Trả chế độ trước. Người chơi đi lại được.', code: { s: 'finished', a: 263, b: 263 } },
        { from: 'g', to: 'q', msg: 'record_event(TALKED_TO, id)', text: 'Sau đó mới ghi “đã nói chuyện với người này”, gọi qua `_record()`. Nhiệm vụ có thể sang bước mới.', code: { s: 'finished', a: 264, b: 264 } },
      ],
    },
    walk: [
      { s: 'wire', text: 'Phần **nối dây**: `GameplayRoot` đăng ký nghe signal của các phần khác. Nếu chỉ có đoạn này thì `GameplayRoot` chưa phải Mediator. Nó chỉ là composition root: nơi tạo object và nối chúng với nhau lúc khởi động.', notes: [{ line: 75, has: 'dialogue_box.bind(dialogue)', t: 'Hộp thoại được nối trước nên nghe tin trước. Nó đóng câu cũ xong, Mediator mới mở cuộc mới. Thứ tự nối cũng là một luật phối hợp.' }] },
      { s: 'request', text: 'Phần **điều phối**: hỏi `QuestTracker`, hỏi `target`, rồi chọn việc phải làm. `QuestTracker` và `target` không biết nhau.', notes: [{ line: 192, has: 'if lines == null', t: 'Cả hai nơi đều không có lời thoại. Vậy thì xong ngay, không mở hộp thoại.' }] },
      { s: 'finished', text: 'Nghe signal `finished`, Mediator làm năm việc theo đúng thứ tự. Đó là gỡ chân dung, báo NPC đã xong, đặt thời gian chờ, trả chế độ, rồi ghi sự kiện.', notes: [{ line: 263, has: 'modes.release', t: 'Phải đứng trước `_record()`. Người kế tiếp chỉ được nói khi chế độ đã về EXPLORE, tức là đi lại tự do.' }] },
      { s: 'updated', text: 'Đoạn này cho thấy vì sao thứ tự trên quan trọng. An và Huy là hai NPC đứng cùng quầy trong tòa A. An trao thẻ sinh viên xong thì Huy nói tiếp ngay. Việc đó chỉ xảy ra khi người chơi đang rảnh, tức là `modes.is_exploring()` đúng. Nếu ghi sự kiện trước rồi mới trả chế độ thì người chơi vẫn đang bận, và Huy không nói gì.', notes: [] },
    ],
    benefits: [
      '`QuestTracker`, `DialogueRunner`, `ModeController` có bộ test riêng, chạy mà không cần `GameplayRoot`.',
      'Muốn biết nhấn E trước một NPC thì chuyện gì xảy ra, đọc một file là thấy cả luồng phối hợp.',
      'Đổi cách phối hợp (ví dụ thêm 0,3 giây chờ sau khi hội thoại đóng) không phải sửa bộ dò hay hộp thoại.',
    ],
    without: '`InteractionDetector` sẽ phải biết nhiệm vụ, hội thoại, chế độ và nhân vật. `DialogueRunner` khi hết thoại phải tự mở khóa người chơi và ghi nhiệm vụ. Rất khó test riêng từng phần, và thứ tự các bước nằm rải ở nhiều file.',
    withoutCode: `# Phác họa, KHÔNG có trong game
class_name InteractionDetector
var quests: QuestTracker        # bộ dò mà phải biết
var dialogue: DialogueRunner    # gần hết hệ thống
var modes: ModeController
var player: Player

func request_interaction():
	var lines = quests.dialogue_for(focus.subject_id)
	if lines == null: lines = focus.current_dialogue()
	dialogue.start(lines, focus.subject_id)
	modes.request(ModeController.Mode.DIALOGUE)
	player.set_controls_enabled(false)
	# … còn lúc hội thoại đóng thì ai mở khóa, ai ghi nhiệm vụ?`,
    limits: [
      '`GameplayRoot` dài 348 dòng, hơn gấp đôi mức khoảng 150 mà chính chú thích của nó đặt ra. Đây là dấu hiệu tiến gần God object.',
      'Chú thích nói lớp không giữ luật chơi, nhưng `allow_student_activity()` là một luật: đang ở bước nhận thẻ sinh viên thì chưa được vào khu khác hay chơi minigame.',
      'Không phải mọi lời gọi đều qua Mediator: `DialogueBox` gọi thẳng `DialogueRunner`, `QuestHud` nghe thẳng `QuestTracker`.',
      '`GameShell` là gốc nối dây thứ hai (778 dòng). Quyết định ghi nhận hai gốc, PD-089, vẫn ở trạng thái Proposed.',
      'Class giao diện `GateOpening` nhận cả `GameplayRoot` trong `bind()`. Tài liệu dự án ghi rõ là không nên lặp lại cách này.',
    ],
    drift: [
      { t: 'Báo cáo ghi `GameplayRoot` 345 dòng, nay là 348. Ba dòng thêm vào giữ `_stamina` chung cho nhân vật khi đổi màn chơi.', s: 'bind' },
      { t: 'Báo cáo trích `_on_dialogue_finished()` ở dòng 252–261, nay bắt đầu ở dòng 255. Đoạn trích dừng trước bốn dòng cuối về `_travel_after` (lựa chọn trong hội thoại đưa người chơi tới chỗ chơi); các dòng này đã có từ commit của báo cáo.', s: 'finished' },
      { t: 'Chú thích Hình 7.16 viết “mọi lời gọi giữa các thành phần đều đi qua GameplayRoot”. Câu này nói quá, kể cả ở commit của báo cáo: `DialogueBox` gọi thẳng `_runner.advance()` và `_runner.choose()`.', s: 'box' },
      { t: 'Báo cáo giải thích không có Mediator trừu tượng “vì chỉ cần một bộ điều phối”. Thực ra client còn `GameShell`, `MinigamesWiring` và nhiều bộ khác. Lý do chắc hơn: mỗi bộ có nhóm Colleague riêng, không bộ nào cần thay bằng bộ khác.' },
      { t: 'Báo cáo (7.3.4) ghi `GameShell` 726 dòng, nay là 778.' },
    ],
    recall: [
      ['Người chơi vừa nhấn E. Bộ dò phím E có tự mở hộp thoại không?', 'Không. Nó chỉ phát signal báo tin. `GameplayRoot` nghe được, hỏi nhiệm vụ có lời thoại riêng không, rồi mới mở hội thoại.'],
      ['Nếu bỏ `GameplayRoot`, để các phần tự gọi nhau thì vướng gì?', 'Bộ dò phím E phải biết cả nhiệm vụ lẫn lời thoại. Thứ tự các bước nằm rải ở nhiều file, sửa một chỗ dễ sót chỗ khác.'],
    ],
    cite: [{ rp: '7.2.4', note: 'Mediator trong đồ án' }, { s: 'request' }, { s: 'talk' }, { s: 'finished' }, { s: 'mode' }],
  },

  quiz: [
    { id: 'med-q1', stage: 1, level: 1, core: true, q: 'Dấu hiệu nào cho thấy nên nghĩ tới Mediator?', options: [
      { t: 'Một class có nhiều cách tính khác nhau và cách tính hay được thêm mới', why: 'Đó là Strategy: thay thuật toán.' },
      { t: 'Nhiều đối tượng gọi chéo lẫn nhau theo luật phức tạp, sửa một luật phải mở nhiều class', ok: true, why: 'Đúng: độ rối nằm ở cách phối hợp, không ở từng đối tượng.' },
      { t: 'Một thư viện có quá nhiều class, bên ngoài chỉ cần vài thao tác thông dụng', why: 'Đó là Facade: cửa vào đơn giản cho bên ngoài.' },
      { t: 'Một đối tượng đổi dữ liệu và nhiều nơi chỉ cần được báo để tự cập nhật', why: 'Chỉ phát tin một chiều thì Observer là đủ.' } ] },
    { id: 'med-q2', stage: 1, level: 1, core: true, q: 'Khi một thành viên trong nhóm (Colleague) thay đổi, nó nên làm gì?', options: [
      { t: 'Báo cho Mediator, không cần biết ai sẽ phản ứng', ok: true, why: 'Đúng: ai phải làm gì tiếp theo là việc của Mediator.' },
      { t: 'Gọi các thành viên liên quan, rồi báo lại cho Mediator', why: 'Vẫn gọi chéo nhau thì chưa giải quyết được gì.' },
      { t: 'Hỏi Mediator danh sách thành viên rồi tự gọi từng cái', why: 'Khi đó quy tắc phối hợp vẫn nằm trong từng thành viên.' },
      { t: 'Chờ Mediator tới hỏi định kỳ xem có gì mới không', why: 'Mediator không cần hỏi liên tục. Thành viên chủ động báo.' } ] },
    { id: 'med-q3', stage: 1, level: 2, core: true, q: 'Điểm phân biệt đúng nhất giữa Facade và Mediator là gì?', options: [
      { t: 'Facade không được gọi phương thức của class khác, còn Mediator thì được', why: 'Facade luôn gọi các class phía sau nó. Đó chính là việc của nó.' },
      { t: 'Mediator luôn cần một interface, còn Facade luôn là một class cụ thể', why: 'Cả hai đều có thể có hoặc không có interface.' },
      { t: 'Facade là cửa vào cho bên ngoài; Mediator điều phối các thành viên, và họ báo tin về nó', ok: true, why: 'Đúng: Hà nghe Nam, Linh báo tin rồi giao việc. Lễ tân thì chỉ nhận lời của khách và gọi các bộ phận.' },
      { t: 'Facade chỉ dùng cho hai class, còn Mediator dùng khi có từ ba class trở lên', why: 'Số lượng class không quyết định pattern.' } ] },
    { id: 'med-q11', stage: 2, level: 1, core: true, q: 'Vì sao phần nói chuyện với NPC hợp với Mediator?', options: [
      { t: 'Vì mỗi NPC có một cách nói chuyện và cần đổi cách lúc chạy', why: 'Nhiều cách làm thay cho nhau là bài toán của Strategy.' },
      { t: 'Vì người chơi cần quay lại câu thoại đã đọc lúc trước', why: 'Lưu lại để quay về là việc của Memento.' },
      { t: 'Vì chỉ có một class lo hết, không cần phối hợp với ai', why: 'Nếu chỉ có một class thì không có gì để điều phối.' },
      { t: 'Vì nhiều phần của game phải cùng chạy, theo đúng thứ tự', ok: true, why: 'Đúng: dò phím E, nhiệm vụ, lời thoại, khóa di chuyển phải khớp nhau. `GameplayRoot` giữ thứ tự đó.' } ] },
    { id: 'med-q5', stage: 2, level: 1, core: true, q: 'Khi nói chuyện với NPC, class nào đứng giữa điều phối (ConcreteMediator)?', options: [
      { t: '`DialogueRunner`', why: 'Chỉ chạy các câu thoại, không biết nhiệm vụ hay nhân vật. Đây là Colleague.' },
      { t: '`ModeController`', why: 'Nghe tên giống người điều khiển, nhưng nó chỉ giữ chế độ và phát signal. Đây là Colleague.' },
      { t: '`QuestTracker`', why: 'Giữ luật nhiệm vụ, không điều phối hệ thống khác. Đây là Colleague.' },
      { t: '`GameplayRoot`', ok: true, why: 'Đúng: nhận signal, hỏi các hệ thống rồi quyết định bước tiếp theo.' } ] },
    { id: 'med-q6', stage: 2, level: 2, s: 'request', q: 'Nhiệm vụ không có lời thoại riêng, và `target.current_dialogue()` cũng trả về `null`. Chuyện gì xảy ra?', options: [
      { t: '`_talk()` mở một hộp thoại trống', why: 'Hàm đã `return` trước khi tới `_talk()`.' },
      { t: 'Tương tác bắt đầu và kết thúc ngay, không có hội thoại', ok: true, why: 'Đúng: gọi `interact()` rồi `finish_interaction()` và thoát.' },
      { t: 'Không có gì xảy ra, target không được báo', why: 'Target vẫn nhận `interact()`, nên có thể tự làm việc của nó.' },
      { t: 'Mediator hỏi `QuestTracker` thêm một lần nữa', why: 'Đoạn code chỉ gọi `dialogue_for()` một lần.' } ] },
    { id: 'med-q7', stage: 2, level: 2, s: 'colleague', q: 'Đoạn code cho biết gì về quan hệ giữa Colleague và Mediator trong game?', options: [
      { t: 'Colleague phát signal, không giữ tham chiếu tới Mediator', ok: true, why: 'Đúng: khác bản GoF, nơi Colleague giữ tham chiếu tới Mediator.' },
      { t: 'Colleague gọi thẳng `GameplayRoot` qua một biến toàn cục', why: 'Không có tên `GameplayRoot` nào trong đoạn code; dự án cũng không dùng autoload.' },
      { t: 'Colleague tự mở hội thoại rồi mới báo cho Mediator', why: 'Nó chỉ `emit`, không đụng tới hội thoại.' },
      { t: 'Colleague chờ Mediator trả về lời thoại qua signal', why: '`emit` không nhận giá trị trả về. `true` ở đây chỉ nghĩa là đã phát yêu cầu.' } ] },
    { id: 'med-q8', stage: 2, level: 2, s: 'finished', q: 'Vì sao `modes.release()` phải chạy trước `_record()`?', options: [
      { t: 'Vì `_record()` xóa mất chế độ hiện tại', why: '`_record()` chỉ gửi sự kiện cho nhiệm vụ, không đụng tới chế độ.' },
      { t: 'Vì hộp thoại chỉ đóng khi chế độ đã được trả', why: '`DialogueBox` tự ẩn khi nghe `finished`, không chờ chế độ.' },
      { t: 'Vì nhiệm vụ tiến lên có thể mở cuộc thoại mới, và việc đó cần chế độ EXPLORE', ok: true, why: 'Đúng: `_on_quest_updated()` chỉ gọi `_talk()` cho người kế tiếp khi `modes.is_exploring()`.' },
      { t: 'Không có lý do, đảo hai dòng thì kết quả vẫn y như cũ', why: 'Đảo lại thì sau khi An trao thẻ, Huy không nói tiếp nữa.' } ] },
    { id: 'med-q9', stage: 2, level: 3, s: 'wire', q: 'Nếu `GameplayRoot` chỉ có đoạn code này và các signal nối thẳng hệ thống này sang hệ thống kia, nên gọi nó là gì?', options: [
      { t: 'Composition root: chỉ tạo và nối dây', ok: true, why: 'Đúng: cái làm nó thành Mediator là các hàm như `_talk()`, `_on_mode_changed()` quyết định lúc chạy.' },
      { t: 'Vẫn là Mediator, vì nó biết mọi class', why: 'Biết nhiều class chưa đủ, phải giữ luật phối hợp.' },
      { t: 'Facade, vì nó gom nhiều hệ thống', why: 'Không có cửa vào đơn giản nào cho bên ngoài trong đoạn này.' },
      { t: 'Singleton, vì chỉ có một `GameplayRoot`', why: 'Singleton là class tự bảo đảm chương trình chỉ có một object của nó. `GameplayRoot` chỉ tình cờ được tạo một cái, class không ép buộc điều đó.' } ] },
    { id: 'med-q10', stage: 2, level: 3, s: 'box', q: '`DialogueBox` gọi thẳng `_runner.advance()`, không qua `GameplayRoot`. Đánh giá nào hợp lý nhất?', options: [
      { t: 'Game không dùng Mediator, vì đã có hai class gọi thẳng nhau', why: 'Một đường nối thẳng không xóa vai trò điều phối ở các luồng còn lại.' },
      { t: 'Đây là lỗi, hộp thoại sẽ sang câu mà nhiệm vụ không biết', why: 'Nhiệm vụ chỉ cần biết khi hội thoại kết thúc, qua `finished`.' },
      { t: 'Chấp nhận được: việc chỉ của hai bên, không cần luật phối hợp chung', ok: true, why: 'Đúng: cho đi vòng chỉ làm Mediator dài thêm. Nhưng đừng nói “mọi lời gọi đều qua GameplayRoot”.' },
      { t: 'Bắt buộc phải vậy, vì Mediator không gọi được `DialogueRunner`', why: '`GameplayRoot` tự tạo và gọi `dialogue.start()`.' } ] },
  ],

  cards: [
    { id: 'med-c1', stage: 1, f: 'Mediator giải quyết bài toán gì?', b: 'Nhiều object gọi chéo nhau theo nhiều quy tắc. Mediator gom quy tắc đó vào một object đứng giữa, để chúng không phải biết nhau.' },
    { id: 'med-c2', stage: 1, f: 'Ba vai trò trong Mediator?', b: '**ConcreteMediator**: đứng giữa, giữ quy tắc. **Colleague**: làm việc của mình và báo tin. **Mediator**: interface quy định cách báo tin, có thể bỏ.' },
    { id: 'med-c3', stage: 1, f: 'Mediator hay Facade: hỏi câu gì?', b: 'Các thành viên có báo tin về người đứng giữa không? Có → Mediator. Chỉ người ngoài gọi vào → Facade.' },
    { id: 'med-c4', stage: 1, f: 'Mediator hay Observer: hỏi câu gì?', b: 'Có nơi nào giữ quy tắc phối hợp chung không? Có → Mediator. Chỉ báo tin, ai nghe thì tự lo → Observer.' },
    { id: 'med-c5', stage: 2, f: 'Mediator nằm ở đâu trong game?', b: 'Phần nói chuyện với NPC. Đứng giữa: `GameplayRoot`. Colleague: `InteractionDetector` (phím E), `QuestTracker` (nhiệm vụ), `DialogueRunner` (lời thoại)…' },
    { id: 'med-c9', stage: 2, f: 'Vì sao phần nói chuyện với NPC cần Mediator?', b: 'Nhiều phần phải chạy đúng thứ tự. Nếu tự gọi nhau, thứ tự nằm rải ở nhiều file, sửa một chỗ dễ sót chỗ khác.' },
    { id: 'med-c7', stage: 2, f: 'Mediator trong game khác gì bản trong sách?', b: 'Không có interface Mediator. Các bên phát signal, không giữ sẵn Mediator để gọi. Signal lo đưa tin (Observer), `GameplayRoot` lo quyết định (Mediator).' },
    { id: 'med-c8', stage: 2, f: 'Mediator trong game có điểm yếu nào nên tự nêu?', b: '`GameplayRoot` dài 348 dòng, mức nhóm tự đặt là khoảng 150. Nó còn giữ một luật chơi. Hộp thoại vẫn gọi thẳng `DialogueRunner`.' },
  ],

  viva: [
    { id: 'med-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Mediator pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'prob', label: 'Vấn đề: nhiều đối tượng gọi chéo, phụ thuộc lẫn nhau', w: 3, any: ['gọi chéo', 'nhắc nhau', 'tự nhắc', 'nhắc lẫn nhau', 'tự thương lượng', 'không nói chuyện với nhau', 'gọi lẫn nhau', 'gọi thẳng nhau', 'gọi trực tiếp', 'gọi qua gọi lại', 'phụ thuộc lẫn nhau', 'phụ thuộc chéo', 'biết lẫn nhau', 'phải biết nhau', 'chằng chịt', 'liên kết chéo', 'tightly coupled', 'ràng buộc chặt', 'mạng lưới', 'mạng nhện', 'nhiều đối tượng + phối hợp', 'nhiều đối tượng + tương tác', 'nhiều object + nhau', 'réo nhau', 'gọi nhau', 'gọi loạn', 'cầm tham chiếu tới', 'tham chiếu tới các', 'giữ tham chiếu tới nhau', 'mớ dây', 'spaghetti', 'dính nhau', 'dính chặt', 'dính vào nhau', 'biết nhau quá nhiều', 'sửa một + hỏng', 'rối rắm', 'rối tung', 'rối loạn', 'rối như', 'phụ thuộc vào nhau', 'tham chiếu lẫn nhau', 'tham chiếu nhau', 'liên hệ trực tiếp', 'giao tiếp trực tiếp', 'nhiều đối tượng + nhau', 'nhiều lớp + nhau', 'nhiều class + nhau'], hint: 'Trước khi có Mediator, các đối tượng liên hệ với nhau thế nào?' },
        { id: 'hub', label: 'Gom luật phối hợp vào một đối tượng trung gian', w: 4, any: ['trung gian', 'điều phối', 'đầu mối', 'mediator giữ luật', 'mediator giữ logic', 'mediator chứa', 'gom + phối hợp', 'tập trung + luật', 'tập trung + logic', 'luật phối hợp', 'logic phối hợp', 'centralize', 'đứng giữa', 'ở giữa', 'trọng tài', 'đạo diễn', 'tổng đài', 'kịch bản', 'luật + một chỗ', 'luật + một nơi', 'luật + dồn', 'ai làm gì', 'lớp giữa', 'mediator quyết định', 'mediator xử lý', 'xử lý tương tác', 'quy tắc phối hợp', 'quyết định ai', 'quyết định thứ tự', 'giữ quy tắc', 'giữ các quy tắc', 'giữ mọi quy tắc', 'nhớ quy tắc', 'gom quy tắc', 'trưởng bàn', 'quy tắc + một', 'quản lý cách', 'quản lý tương tác', 'logic tương tác', 'logic + một lớp', 'luật + một lớp', 'logic + lớp riêng', 'luật + lớp riêng'], hint: 'Luật phối hợp được chuyển đi đâu?' },
        { id: 'loose', label: 'Colleague chỉ báo tin, không biết nhau; ràng buộc lỏng', w: 3, any: ['chỉ báo', 'báo người đó', 'báo cho người', 'báo cho một', 'báo với người', 'chỉ cần báo', 'báo cho mediator', 'báo tin', 'chỉ biết mediator', 'chỉ nói chuyện với', 'không cần biết nhau', 'không còn biết nhau', 'không phải biết nhau', 'không biết nhau', 'loose coupling', 'ràng buộc lỏng', 'ghép nối lỏng', 'liên kết lỏng', 'giảm phụ thuộc', 'giảm coupling', 'hình sao', 'sửa một chỗ', 'sửa một nơi', 'sửa ở một', 'dễ dùng lại', 'tái sử dụng', 'không cần biết có ai', 'chỉ cần nói với', 'chỉ nói với', 'chỉ cần gọi mediator', 'báo về', 'khỏi biết nhau', 'đúng một file', 'mở một file', 'không gọi nhau nữa', 'khỏi phải tự nhắc', 'không phải tự nhắc', 'không phải nhắc nhau', 'khỏi nhắc nhau', 'có gì thì báo', 'không phụ thuộc nhau', 'không còn phụ thuộc', 'gửi sự kiện', 'gửi cho mediator', 'thông báo cho mediator', 'qua mediator', 'không giữ tham chiếu', 'giảm sự phụ thuộc', 'chỉ liên lạc', 'không liên lạc với nhau', 'không gọi nhau', 'không còn gọi nhau', 'độc lập hơn', 'chỉ thông báo', 'thông báo cho lớp', 'báo cho nó', 'báo cho lớp', 'chỉ gửi', 'dùng ở nơi khác'], hint: 'Sau khi có Mediator, mỗi Colleague còn phải biết những gì?' },
      ],
      wrong: [{ any: ['mediator là giao diện đơn giản', 'mediator là một giao diện đơn giản', 'mediator là tạo giao diện đơn giản', 'mediator tạo giao diện đơn giản', 'mediator tạo ra giao diện đơn giản', 'mediator cung cấp giao diện đơn giản', 'mediator cung cấp một giao diện đơn giản', 'mediator đưa ra giao diện đơn giản', 'mediator là interface đơn giản', 'mediator cung cấp interface đơn giản', 'mediator cung cấp một interface đơn giản', 'mediator tạo interface đơn giản', 'mediator che giấu hệ', 'mediator dùng để che giấu', 'mediator giúp che giấu'], fix: 'Che một hệ con sau giao diện đơn giản là **Facade**. Mediator lo việc phối hợp giữa các đối tượng.' }],
      model: 'Mediator dùng khi nhiều đối tượng gọi chéo lẫn nhau theo những luật phức tạp, nên sửa một luật phải mở nhiều class. Ta gom các luật phối hợp đó vào một đối tượng trung gian. Mỗi đối tượng, gọi là Colleague, chỉ báo cho Mediator biết mình vừa thay đổi, còn Mediator quyết định ai làm gì tiếp theo. Nhờ vậy các Colleague không cần biết nhau, dễ dùng lại, và đổi cách phối hợp thì sửa ở một nơi. Đổi lại, Mediator có thể phình to.',
      memo: 'Ai cũng báo về đài, đài quyết định.',
      follow: [
        { miss: 'loose', q: 'Vậy sau khi áp dụng, một Colleague còn phải biết những class nào?', points: [
          { id: 'only', label: 'Chỉ cần cách báo cho Mediator', w: 6, any: ['chỉ mediator', 'chỉ biết mediator', 'mediator thôi', 'báo cho mediator', 'interface mediator', 'mỗi mediator', 'chỉ cần mediator', 'chỉ cần biết mediator', 'là mediator', 'tới mediator', 'gọi mediator', 'giữ mediator', 'biết mediator', 'biết mỗi mediator', 'báo mediator', 'mình mediator', 'mediator là đủ', 'cho mediator', 'interface của mediator', 'duy nhất mediator'], hint: 'Nó báo tin cho ai?' },
          { id: 'no', label: 'Không biết các Colleague khác', w: 4, any: ['không biết', 'không cần biết', 'không phải biết', 'không giữ', 'không gọi', 'độc lập', 'khỏi cần', 'không hay biết', 'không quan tâm', 'không liên quan', 'không dính', 'không tham chiếu', 'không phụ thuộc', 'không còn phụ thuộc', 'không có thông tin', 'không còn gọi', 'không có tham chiếu', 'không cầm'], hint: 'Còn các Colleague khác thì sao?' } ],
          wrong: [{ any: ['chỉ cần biết các colleague', 'chỉ biết các colleague', 'vẫn biết các colleague', 'gọi thẳng các colleague', 'gọi thẳng colleague'], fix: 'Ngược lại: Colleague chỉ báo cho Mediator, không gọi các Colleague khác.' }],
          model: 'Colleague chỉ cần biết Mediator, tốt nhất là qua interface Mediator. Nó không biết các Colleague khác nên có thể dùng lại ở chỗ khác.' },
        { q: 'Nhược điểm lớn nhất của Mediator là gì, và em xử lý thế nào?', points: [
          { id: 'god', label: 'Mediator phình to thành God object', w: 6, any: ['god object', 'phình', 'quá lớn', 'quá to', 'quá phức tạp', 'ôm quá nhiều', 'quá nhiều việc', 'dồn vào một', 'béo', 'dài ra', 'càng dài', 'to dần', 'lớn dần', 'cồng kềnh', 'cái gì cũng', 'việc gì cũng', 'ôm đồm', 'ôm hết', 'ngày càng to', 'ngày càng lớn', 'ngày càng nhiều', 'quá tải', 'quá dài', 'quá nhiều luật', 'quá nhiều logic', 'tập trung quá nhiều', 'khó bảo trì', 'khổng lồ', 'quá nhiều trách nhiệm', 'quá nhiều chức năng'], hint: 'Mọi luật mới đều được thêm vào đâu?' },
          { id: 'split', label: 'Tách theo nhóm chức năng', w: 4, any: ['tách', 'chia nhỏ', 'chia thành', 'nhiều mediator', 'chia theo', 'bứng', 'vài mediator', 'mediator nhỏ', 'class riêng', 'lớp riêng', 'xé ra', 'xé nó', 'xé nhỏ', 'cắt ra', 'cắt nhỏ', 'cắt bớt', 'cắt thành', 'nhiều lớp', 'sang lớp khác', 'sang class khác', 'mỗi cái lo'], hint: 'Khi một class quá lớn, ta làm gì?' } ],
          model: 'Mọi luật mới đều dồn vào Mediator nên nó dễ phình to thành God object. Cách xử lý là tách thành nhiều mediator nhỏ, mỗi cái lo một nhóm chức năng.' },
      ] },
    { id: 'med-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Mediator cho phần nói chuyện với NPC? Nếu không dùng thì sao?',
      points: [
        { id: 'why', label: 'Một lần nói chuyện cần nhiều phần phối hợp, đúng thứ tự', w: 3, any: ['nhiều phần', 'nhiều hệ thống', 'nhiều class', 'nhiều lớp', 'nhiều bên', 'nhiều bộ phận', 'nhiều đối tượng', 'nhiều object', 'nhiều thứ', 'nhiều việc', 'phối hợp', 'khớp nhau', 'ăn khớp', 'cùng chạy', 'cùng làm', 'đúng thứ tự', 'theo thứ tự', 'nhiệm vụ + thoại', 'phím e + thoại', 'phím e + nhiệm vụ'], hint: 'Nhấn E một cái thì những phần nào của game phải chạy?' },
        { id: 'bad', label: 'Không dùng: các phần gọi chéo nhau, thứ tự nằm rải rác, dễ sót', w: 4, any: ['gọi chéo', 'gọi lẫn nhau', 'gọi thẳng nhau', 'gọi nhau loạn', 'sẽ gọi nhau', 'tự gọi', 'tự nhắc', 'phải biết cả', 'phải biết nhiệm vụ', 'phải biết quá nhiều', 'biết quá nhiều', 'biết cả', 'biết hết', 'phụ thuộc lẫn nhau', 'phụ thuộc vào nhau', 'phụ thuộc nhau', 'dính nhau', 'dính chặt', 'rải rác', 'nằm rải', 'rải ra', 'nằm khắp', 'nhiều file', 'nhiều nơi', 'nhiều chỗ', 'dễ sót', 'bỏ sót', 'dễ quên', 'quên nhắc', 'sai thứ tự', 'lộn thứ tự', 'loạn thứ tự', 'dễ sai', 'dễ hỏng', 'khó sửa', 'khó theo dõi', 'khó kiểm soát', 'rối', 'chằng chịt', 'nhắc nhau'], hint: 'Thử để bộ dò phím E tự lo cả nhiệm vụ lẫn lời thoại.' },
        { id: 'good', label: 'Dùng rồi: quy tắc gom về GameplayRoot, đọc và sửa một nơi, từng phần độc lập', w: 3, any: ['một nơi', 'một chỗ', 'một file', 'một class', 'một lớp', 'gom về', 'gom vào', 'gom lại', 'gom hết', 'tập trung', 'gameplayroot quyết định', 'gameplayroot điều phối', 'gameplayroot lo', 'gameplayroot giữ', 'đọc gameplayroot', 'sửa gameplayroot', 'không phải biết nhau', 'không cần biết nhau', 'không biết nhau', 'không phải gọi nhau', 'không cần gọi nhau', 'không gọi nhau', 'chỉ báo tin', 'chỉ cần báo', 'độc lập', 'kiểm tra riêng', 'test riêng', 'dùng lại', 'dễ sửa', 'dễ đọc'], hint: 'Muốn biết việc gì chạy trước, việc gì chạy sau thì em mở file nào?' },
      ],
      model: 'Một lần nói chuyện với NPC cần nhiều phần cùng chạy: dò phím E, nhiệm vụ, lời thoại, khóa di chuyển. Chúng phải chạy đúng thứ tự. Nếu không dùng Mediator, bộ dò phím E phải tự gọi cả nhiệm vụ lẫn lời thoại, còn thứ tự các bước nằm rải ở nhiều file nên sửa rất dễ sót. Em gom quy tắc phối hợp về GameplayRoot. Các phần kia chỉ báo tin, không phải gọi nhau, và muốn đổi thứ tự thì em sửa một nơi.',
      memo: 'Nhiều phần, một thứ tự, một người giữ.',
      follow: [
        { miss: 'bad', q: 'Vậy để bộ dò phím E tự gọi nhiệm vụ rồi tự mở hội thoại thì có gì không ổn?', points: [
          { id: 'mix', label: 'Bộ dò phải biết quá nhiều phần khác, sửa một chỗ kéo theo chỗ khác', w: 10, any: ['biết nhiều', 'biết quá nhiều', 'phải biết', 'biết cả', 'biết hết', 'phụ thuộc', 'dính', 'nhiều việc', 'ôm', 'không phải việc của', 'rải', 'nhiều file', 'nhiều nơi', 'nhiều chỗ', 'dễ sót', 'dễ quên', 'dễ sai', 'dễ hỏng', 'hỏng', 'ảnh hưởng', 'rối', 'khó sửa', 'khó đọc', 'khó kiểm tra', 'khó test', 'khó dùng lại', 'kéo theo'], hint: 'Việc của bộ dò chỉ là biết người chơi vừa nhấn E.' } ],
          model: 'Bộ dò chỉ cần biết người chơi vừa nhấn E. Nếu tự lo hết, nó phải biết cả nhiệm vụ lẫn lời thoại. Khi đó sửa phần nào cũng có thể phải sửa bộ dò, và khó kiểm tra riêng nó.' },
        { q: 'Dùng Mediator ở đây thì phải chịu nhược điểm gì?', points: [
          { id: 'lim', label: 'GameplayRoot phình to vì quy tắc dồn vào đó', w: 10, any: ['phình', 'quá dài', 'dài hơn', 'dài ra', 'khá dài', '348', 'gấp đôi', 'vượt mức', 'quá to', 'to dần', 'quá lớn', 'lớn dần', 'quá nhiều việc', 'nhiều quy tắc', 'dồn vào', 'dồn hết', 'dồn về', 'ôm', 'god object', 'cồng kềnh', 'luật chơi'], hint: 'Quy tắc nào cũng gom về một class thì class đó sẽ ra sao?' } ],
          model: 'Quy tắc dồn hết về GameplayRoot nên class này phình to. Nó đã dài 348 dòng, hơn gấp đôi mức khoảng 150 mà nhóm tự đặt, và còn giữ một luật chơi.' },
      ] },
    { id: 'med-v2', level: 'co-ban', kind: 'khac', q: 'Mediator khác Facade ở chỗ nào? Cả hai đều có một class đứng giữa nhiều class khác.',
      points: [
        { id: 'fac', label: 'Facade: cửa vào đơn giản cho người bên ngoài', w: 4, any: ['facade + hệ con', 'facade + hệ thống con', 'facade + subsystem', 'facade + bên ngoài', 'facade + người ngoài', 'facade + từ ngoài', 'facade + cửa', 'facade + một chiều', 'facade + giao diện đơn giản', 'facade + interface đơn giản', 'facade + dùng đơn giản', 'facade + cho đơn giản', 'facade che', 'facade đơn giản hóa', 'facade thì đơn giản', 'facade + dễ dùng', 'facade + dễ gọi', 'facade + dễ xài', 'facade + gói', 'facade + gọi một', 'facade + ở ngoài', 'facade + ngoài hỏi', 'facade + khách', 'facade + client', 'facade + mặt tiền', 'facade + lễ tân', 'facade + lối vào'], hint: 'Lễ tân khách sạn phục vụ khách hay phục vụ nhà bếp?' },
        { id: 'med', label: 'Mediator: giữ quy tắc phối hợp, quyết định ai làm gì', w: 4, any: ['luật phối hợp', 'logic phối hợp', 'quy tắc phối hợp', 'cách phối hợp', 'quyết định ai', 'mediator quyết định', 'mediator điều phối', 'mediator giữ luật', 'mediator giữ quy tắc', 'mediator giữ logic', 'mediator chứa', 'mediator + điều phối', 'mediator + phối hợp', 'mediator + quyết định', 'mediator + trong nhóm', 'mediator + thành viên', 'mediator + bên trong', 'mediator + ăn khớp', 'mediator + khớp nhau', 'mediator + giao việc', 'kịch bản', 'đạo diễn', 'ai làm gì', 'quyết ai', 'mediator + ra lệnh', 'mediator + chỉ huy', 'bảo từng người làm', 'bảo từng bên làm', 'bảo ai làm', 'bảo họ làm', 'mediator + quy tắc', 'mediator + giữa các', 'trưởng bàn'], hint: 'Hà làm gì sau khi nghe Nam báo tin?' },
        { id: 'dir', label: 'Thành viên báo tin về Mediator; các class sau Facade thì không báo về Facade', w: 2, any: ['báo tin về', 'báo tin cho', 'báo về', 'báo cho', 'báo lại', 'báo lên', 'báo ngược', 'gửi tin', 'chỉ báo tin', 'không báo tin', 'thông báo cho mediator', 'hai chiều', 'một chiều', 'qua lại', 'không biết facade', 'không biết tới facade', 'không biết đến facade', 'không biết có facade', 'không biết sự tồn tại', 'chỉ nhận việc', 'chỉ có người ngoài gọi', 'chỉ người ngoài gọi'], hint: 'Các class bên trong có báo tin về cho người đứng giữa không?' },
      ],
      swap: 'Bạn đang nói ngược. Facade là cửa vào cho người bên ngoài. Mediator nghe các thành viên trong nhóm báo tin rồi quyết định ai làm gì.',
      // Cụm từ kèm từ nối (“thì giữ…”, “giống lễ tân”) để câu “giữ quy tắc thì là Mediator, còn cửa vào thì là Facade” không bị coi là nói ngược.
      sides: [
        { name: ['mediator', 'gameplayroot'], says: ['thì giữ', 'nó giữ', 'là giữ', 'để giữ', 'giữ quy tắc phối hợp', 'giữ luật phối hợp', 'nhớ quy tắc', 'thì quyết định', 'nó quyết định', 'rồi quyết định', 'mới quyết định', 'bàn quyết định', 'thì điều phối', 'nó điều phối', 'để điều phối', 'điều phối các', 'điều phối mấy', 'phối hợp với nhau', 'thì ra lệnh', 'bảo từng', 'bảo họ làm', 'giống trưởng bàn', 'như trưởng bàn', 'là trưởng bàn', 'thì trưởng bàn', 'lo cho người trong', 'lo người trong', 'lo cho các thành viên', 'cho người trong nhóm', 'các thành viên báo', 'thành viên bên trong báo', 'các bên báo', 'mọi người báo', 'họ báo', 'cũng báo', 'nghe báo', 'nam báo', 'linh báo', 'linh báo tin', 'hai chiều', 'ăn khớp'] },
        { name: ['facade', 'façade'], says: ['người ngoài gọi', 'phục vụ khách', 'phục vụ bên ngoài', 'phục vụ người ngoài', 'phục vụ người bên ngoài', 'tiếp khách', 'cho khách', 'cho bên ngoài', 'cho người ngoài', 'cho người bên ngoài', 'để bên ngoài', 'để người ngoài', 'giống lễ tân', 'như lễ tân', 'là lễ tân', 'thì lễ tân', 'khách gọi một', 'cho họ một cửa', 'một cửa cho', 'cửa vào cho', 'cửa vào đơn giản', 'lối vào cho', 'lối vào đơn giản', 'mặt tiền', 'thì che', 'để che', 'che giấu', 'đơn giản hóa', 'giao diện đơn giản', 'interface đơn giản', 'gọi cho dễ', 'giúp gọi dễ', 'từ ngoài vào', 'một chiều', 'phía sau không báo', 'bên trong không báo', 'bếp không báo', 'chỉ nhận việc'] },
      ],
      wrong: [{ any: ['khác nhau ở số lượng', 'khác ở số lượng', 'khác nhau ở số class', 'facade chỉ dùng cho hai class', 'facade dùng cho ít class'], fix: 'Số lượng class không quyết định. Hãy hỏi: người trong nhóm có báo tin về cho người đứng giữa không?' }],
      model: 'Cả hai đều có một class đứng giữa, nhưng phục vụ hai phía khác nhau. Facade phục vụ người bên ngoài: họ gọi một cửa cho đơn giản, giống khách gọi lễ tân khách sạn. Các class bên trong chỉ nhận việc, không báo tin về Facade. Mediator thì lo cho các thành viên trong nhóm. Họ có thay đổi thì báo tin về, rồi Mediator quyết định ai làm gì tiếp theo. Muốn phân biệt, em hỏi: người trong nhóm có báo tin về người đứng giữa không? Có thì là Mediator.',
      memo: 'Facade tiếp khách ngoài, Mediator lo người trong nhóm.',
      follow: [
        { miss: 'med', q: 'Trong câu chuyện bàn đăng ký, nếu bạn đổi môn thì ai quyết định việc tiếp theo, và quyết định gì?', points: [
          { id: 'who', label: 'Hà, trưởng bàn', w: 5, any: ['hà', 'trưởng bàn', 'mediator', 'người đứng giữa'], hint: 'Nam báo tin cho ai?' },
          { id: 'what', label: 'Bảo Linh thay danh sách, bảo Tú khoan đóng dấu', w: 5, any: ['linh', 'tú', 'thay danh sách', 'đổi danh sách', 'danh sách mới', 'khoan đóng dấu', 'chưa đóng dấu', 'không đóng dấu', 'khóa nút', 'cất dấu'], hint: 'Hai người còn lại phải làm gì?' } ],
          model: 'Hà quyết định. Nghe Nam báo đổi môn, Hà bảo Linh thay danh sách lớp và bảo Tú khoan đóng dấu.' },
        { q: 'Còn Observer thì sao? Nếu bỏ Mediator và chỉ dùng Observer cho phần nói chuyện, luật phối hợp sẽ nằm ở đâu?', points: [
          { id: 'scatter', label: 'Rải ở từng observer', w: 6, any: ['rải rác', 'phân tán', 'từng observer', 'mỗi observer', 'nhiều nơi', 'nhiều class', 'nhiều lớp', 'nằm khắp', 'mỗi class', 'mỗi lớp', 'mỗi hệ thống', 'từng hệ thống', 'vỡ vụn', 'mỗi thằng', 'mỗi bên', 'mỗi nơi', 'từng hàm', 'từng bên', 'nhiều file', 'mỗi file', 'từng nơi', 'từng lớp', 'từng class', 'mỗi chỗ', 'các observer tự'], hint: 'Mỗi bên nhận tin tự làm gì?' },
          { id: 'order', label: 'Khó kiểm soát thứ tự', w: 4, any: ['thứ tự', 'trình tự', 'khó kiểm soát', 'khó theo dõi', 'không biết ai trước', 'khó tìm', 'chạy trước', 'trước sau', 'ai trước', 'connect trước', 'khó lần', 'khó debug', 'khó hiểu', 'khó hình dung', 'khó nắm'], hint: 'Ai bảo đảm bước nào chạy trước?' } ],
          model: 'Luật sẽ nằm rải rác, mỗi hệ thống nghe signal rồi tự phản ứng. Khi đó khó kiểm soát thứ tự, ví dụ trả chế độ trước rồi mới ghi nhiệm vụ.' },
        { q: 'Trong game em cũng có LevelFacade. Nó khác GameplayRoot chỗ nào?', points: [
          { id: 'lf', label: 'LevelFacade chỉ là điểm truy cập tới các phần của màn chơi', w: 5, any: ['điểm truy cập', 'cửa vào', 'đưa ra', 'cung cấp', 'truy cập', 'tham chiếu', 'lấy player', 'đơn giản', 'thụ động', 'để lấy', 'cần + lấy', 'lấy các', 'lấy camera', 'lấy ra', 'lối vào', 'nơi chứa', 'chứa tham chiếu', 'chứa các tham chiếu'], hint: 'GameplayRoot lấy gì từ LevelFacade trong bind_level()?' },
          { id: 'gr', label: 'GameplayRoot quyết định và phối hợp', w: 5, any: ['quyết định', 'phối hợp', 'điều phối', 'nghe signal', 'xử lý signal', 'giữ luật', 'luật phối hợp', 'ra lệnh', 'chỉ huy', 'ai làm gì', 'lắng nghe', 'chủ động', 'sắp xếp', 'bảo ai làm'], hint: 'Ai nghe signal và ra lệnh?' } ],
          swap: 'Bạn đang nói ngược. `LevelFacade` chỉ đưa ra các phần của màn chơi. `GameplayRoot` mới nghe tin và quyết định.',
          sides: [{ name: ['gameplayroot'], says: ['nghe signal', 'nghe tin', 'quyết định', 'điều phối', 'phối hợp', 'ra lệnh', 'giữ luật', 'giữ quy tắc', 'bảo ai làm', 'ai làm gì'] }, { name: ['levelfacade', 'level facade'], says: ['điểm truy cập', 'cửa vào', 'lối vào', 'nơi chứa', 'chứa tham chiếu', 'chứa các tham chiếu', 'đưa ra', 'cung cấp'] }],
          model: 'LevelFacade chỉ là điểm truy cập: nó đưa ra player, detector, danh sách NPC của màn chơi. GameplayRoot lấy các phần đó, nghe signal và điều phối chúng.' },
      ] },
    { id: 'med-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Mediator ở đâu? Class nào đứng giữa, nó điều phối những class nào, và chúng báo tin bằng cách nào?',
      points: [
        { id: 'feat', label: 'Tính năng: nói chuyện, tương tác với NPC', w: 2, any: ['nói chuyện', 'tương tác', 'hội thoại', 'npc', 'nhân vật'], hint: 'Tính năng nào của game cần nhiều hệ thống phối hợp?' },
        { id: 'med', label: 'ConcreteMediator là GameplayRoot', w: 3, any: ['gameplayroot', 'gameplay root', 'gameplay_root'], hint: 'Class nào đứng giữa?' },
        { id: 'col', label: 'Nêu ít nhất hai Colleague', w: 3, any: ['interactiondetector + questtracker', 'interactiondetector + dialoguerunner', 'interactiondetector + modecontroller', 'interactiondetector + dialoguebox', 'questtracker + dialoguerunner', 'questtracker + modecontroller', 'questtracker + dialoguebox', 'dialoguerunner + modecontroller', 'dialoguebox + modecontroller', 'player + questtracker', 'player + dialoguerunner', 'player + dialoguebox', 'bộ dò + nhiệm vụ', 'bộ dò + hội thoại', 'bộ dò + thoại', 'phím e + nhiệm vụ', 'phím e + thoại', 'nhiệm vụ + lời thoại', 'nhiệm vụ + chế độ', 'detector + dialogue', 'interactiondetector + quest', 'hội thoại + nhiệm vụ + chế độ', 'detector + quest'], hint: 'Kể tên hai class được GameplayRoot điều phối.' },
        { id: 'sig', label: 'Colleague báo tin bằng signal', w: 2, any: ['signal', 'tín hiệu', 'chuông', 'emit', 'phát sự kiện', 'không giữ tham chiếu', 'không biết gameplayroot', 'không tham chiếu ngược'], hint: 'InteractionDetector báo cho GameplayRoot bằng cách nào?' },
      ],
      wrong: [{ any: ['modecontroller là mediator', 'mediator là modecontroller', 'questtracker là mediator', 'mediator là questtracker', 'dialoguerunner là mediator', 'mediator là dialoguerunner', 'levelfacade là mediator', 'mediator là levelfacade'], fix: 'Mediator là `GameplayRoot`. Các class kia chỉ lo việc riêng và báo tin, còn `LevelFacade` là Facade.' }],
      model: 'Mediator nằm ở phần nói chuyện với NPC. Class đứng giữa là GameplayRoot. Các Colleague gồm InteractionDetector dò lúc người chơi nhấn E, QuestTracker giữ luật nhiệm vụ và DialogueRunner chạy lời thoại. Chúng báo tin bằng signal, giống như bấm chuông, nên không cần biết GameplayRoot là ai. Khi nghe tin, GameplayRoot hỏi xem nhiệm vụ có lời thoại riêng không, mở hội thoại và cho nhân vật đứng yên. Nói xong, nó cho đi lại rồi ghi nhận cho nhiệm vụ.',
      memo: 'Bộ dò báo tin, GameplayRoot quyết, các phần khác làm.',
      follow: [
        { miss: 'col', q: 'Em kể hai Colleague và cho biết mỗi cái báo tin gì?', points: [
          { id: 'c1', label: 'InteractionDetector báo có yêu cầu tương tác', w: 5, any: ['interactiondetector', 'interaction_requested', 'bộ dò', 'nhấn e', 'detector', 'muốn tương tác', 'yêu cầu tương tác', 'tương tác + báo'], hint: 'Ai biết người chơi vừa nhấn E?' },
          { id: 'c2', label: 'DialogueRunner, ModeController hoặc QuestTracker báo tin của mình', w: 5, any: ['dialoguerunner', 'finished', 'modecontroller', 'mode_changed', 'questtracker', 'quest_updated', 'hội thoại + kết thúc', 'hội thoại + xong', 'thoại + xong', 'thoại + hết', 'đổi chế độ', 'chế độ + đổi', 'nhiệm vụ + cập nhật'], hint: 'Ai báo hội thoại đã kết thúc?' } ],
          model: 'InteractionDetector phát interaction_requested khi người chơi nhấn E. DialogueRunner phát finished khi hội thoại kết thúc.' },
        { q: 'Lúc khởi động, GameplayRoot còn tạo các đối tượng và nối signal cho chúng. Chỗ chuyên làm việc đó gọi là composition root. Vậy GameplayRoot là composition root hay Mediator?', points: [
          { id: 'both', label: 'Kiêm cả hai vai trò', w: 4, any: ['cả hai', 'cả 2', 'hai vai trò', 'vừa là', 'kiêm cả', 'kiêm luôn', 'kiêm hai', 'kiêm nhiệm', 'hai việc', 'hai vai', 'hai mũ', 'làm luôn hai'], hint: 'Nó có nhất thiết chỉ làm một vai không?' },
          { id: 'root', label: 'Composition root: tạo và nối dây lúc khởi động', w: 3, any: ['nối dây', 'nối signal', 'nối các signal', 'connect', 'khởi động', 'khởi tạo', '_ready', 'bind_level', 'tạo đối tượng', 'tạo các đối tượng', 'lắp ráp', 'tạo và nối', 'tạo các'], hint: 'Lúc game vừa mở, nó làm gì?' },
          { id: 'med', label: 'Mediator: ra quyết định lúc chạy', w: 3, any: ['quyết định', 'lúc chạy', 'runtime', 'điều phối', '_talk', '_on_interaction_requested', '_on_dialogue_finished', 'phối hợp', 'chỉ đạo', 'ra lệnh', 'chọn thoại', 'chọn câu thoại', 'chọn lời thoại', 'đang chơi', 'ai làm gì', 'bước tiếp', 'trong lúc chơi', 'khi chơi', 'xử lý sự kiện'], hint: 'Phần nào còn hoạt động mỗi khi người chơi nhấn E?' } ],
          wrong: [{ any: ['khởi động nó là mediator', 'khởi động thì là mediator', 'khởi động là mediator', 'lúc chạy nó là composition root', 'lúc chạy thì là composition root', 'lúc chạy là composition root', 'mediator là lúc khởi động', 'composition root là lúc chạy', 'composition root quyết định', 'composition root điều phối'], fix: 'Ngược lại: lúc khởi động, tạo và nối là composition root. Lúc chạy, quyết định bước tiếp theo là Mediator.' }],
          model: 'Nó kiêm cả hai. Lúc khởi động, nó tạo đối tượng và nối signal: đó là composition root. Lúc chạy, mỗi khi người chơi nhấn E, nó quyết định bước tiếp theo: đó là Mediator.' },
      ] },
    { id: 'med-v4', level: 'ung-dung', s: 'talk', q: 'Từ lúc người chơi nhấn E trước một NPC đến khi hội thoại đóng, `GameplayRoot` lần lượt làm những gì?',
      points: [
        { id: 'req', label: 'Nhận interaction_requested từ InteractionDetector', w: 2, any: ['interaction_requested', 'nhận signal', 'nhận tín hiệu', 'phát signal', 'phát tín hiệu', 'detector + signal', 'detector + phát', 'detector + báo', 'detector + tín hiệu', 'detector + gameplayroot nhận', 'bộ dò + phát', 'bộ dò + báo', 'bộ dò + signal', 'yêu cầu tương tác', 'nhận yêu cầu', 'nhận sự kiện', 'nhận được tín hiệu', 'nhận được signal'], hint: 'Tin đầu tiên đến từ đâu?' },
        { id: 'quest', label: 'Hỏi QuestTracker lời thoại nhiệm vụ, không có thì dùng mặc định', w: 3, any: ['dialogue_for', 'hỏi questtracker', 'hỏi quest', 'hỏi nhiệm vụ', 'thoại mặc định', 'lời mặc định', 'current_dialogue', 'questtracker có thoại', 'questtracker + thoại nhiệm vụ', 'lời thoại nhiệm vụ', 'thoại nhiệm vụ', 'thoại của nhiệm vụ', 'thoại của quest', 'thoại cho nhiệm vụ', 'thoại quest', 'thoại riêng', 'câu mặc định', 'chào mặc định', 'nhiệm vụ + mặc định', 'quest + mặc định', 'coi quest', 'xem quest', 'xem nhiệm vụ', 'kiểm tra nhiệm vụ', 'kiểm tra quest', 'thoại + mặc định', 'thoại + bình thường', 'thoại thường'], hint: 'Lời thoại được chọn thế nào?' },
        { id: 'talk', label: 'Chạy hội thoại và xin chế độ DIALOGUE để khóa điều khiển', w: 3, any: ['chế độ dialogue', 'mode dialogue', 'chế độ hội thoại', 'mode.dialogue', 'modes.request', 'modecontroller', 'khóa di chuyển', 'khóa điều khiển', 'khóa nhân vật', 'khóa người chơi', 'khóa player', 'đứng yên', 'không di chuyển được', 'đứng im', 'sang dialogue', 'mode sang', 'chuyển mode', 'đổi mode', 'đổi chế độ', 'chuyển chế độ', 'khóa lại', 'tắt điều khiển', 'khóa input', 'không cho di chuyển', 'không cho người chơi di chuyển', 'chạy hội thoại', 'không cho + đi lại', 'không cho + di chuyển', 'không di chuyển', 'không đi được', 'khởi động hội thoại'], hint: 'Vì sao trong lúc nói chuyện nhân vật không đi được?' },
        { id: 'end', label: 'Kết thúc: trả chế độ và ghi TALKED_TO', w: 2, any: ['talked_to', 'record_event', '_record', 'ghi sự kiện', 'ghi nhận', 'báo cho nhiệm vụ', 'báo cho questtracker', 'báo questtracker', 'trả chế độ', 'trả lại chế độ', 'trả điều khiển', 'trả lại điều khiển', 'trả quyền', 'release', 'mở khóa', 'nhiệm vụ tiến', 'cập nhật nhiệm vụ', 'báo quest', 'cho nhiệm vụ biết', 'đã nói chuyện', 'di chuyển lại', 'bật lại điều khiển', 'về explore', 'về chế độ explore', 'di chuyển trở lại', 'đi lại được', 'hoạt động trở lại'], hint: 'Hội thoại hết thì phải làm hai việc gì?' },
      ],
      wrong: [{ any: ['detector mở hội thoại', 'interactiondetector mở', 'detector gọi dialoguerunner', 'interactiondetector gọi dialoguerunner', 'interactiondetector gọi questtracker', 'npc gọi questtracker', 'npc tự mở hội thoại', 'dialoguerunner khóa player', 'dialoguerunner gọi questtracker'], fix: 'Các hệ thống không gọi thẳng nhau trong luồng này. Mọi bước đó do `GameplayRoot` gọi.' }],
      model: 'InteractionDetector phát interaction_requested. GameplayRoot nhận tin và hỏi QuestTracker có lời thoại nhiệm vụ cho người này không; nếu không thì lấy lời thoại mặc định. Hàm _talk chạy DialogueRunner rồi xin chế độ DIALOGUE. Chế độ đổi thì GameplayRoot khóa di chuyển, tắt detector và ẩn thẻ nhiệm vụ ngay, sau đó _talk mới cho hai nhân vật quay mặt vào nhau. Khi DialogueRunner phát finished, nó kết thúc tương tác, trả chế độ, rồi ghi sự kiện TALKED_TO để nhiệm vụ có thể tiến lên.',
      memo: 'Hỏi, mở, khóa; hết thì trả, ghi.',
      follow: [
        { miss: 'talk', q: 'Ai thực sự khóa di chuyển của nhân vật: ModeController hay GameplayRoot?', points: [
          { id: 'gr', label: 'GameplayRoot, trong _on_mode_changed()', w: 6, any: ['gameplayroot', '_on_mode_changed', 'set_controls_enabled'], hint: 'Hàm nào gọi player.set_controls_enabled()?' },
          { id: 'mc', label: 'ModeController chỉ giữ chế độ và phát mode_changed', w: 4, any: ['chỉ phát', 'phát signal', 'phát tín hiệu', 'mode_changed', 'chỉ giữ', 'chỉ báo', 'không biết player', 'chỉ nhớ', 'chỉ lưu', 'chỉ quản lý', 'chỉ biết mode', 'la lên', 'không có tham chiếu', 'không giữ tham chiếu', 'không biết nhân vật', 'không đụng player', 'chỉ thông báo', 'chỉ đổi', 'chỉ cập nhật', 'thông báo chế độ', 'cập nhật biến', 'không phụ thuộc vào player', 'không phụ thuộc player', 'không gọi player', 'giữ chế độ', 'thông báo khi chế độ', 'báo khi chế độ'], hint: 'ModeController có biết Player không?' } ],
          model: 'GameplayRoot khóa, trong hàm _on_mode_changed. ModeController chỉ giữ chế độ và phát mode_changed, nó không biết Player.' },
        { q: 'Vì sao sau khi hội thoại đóng, nhấn E ngay thì không mở lại?', points: [
          { id: 'delay', label: 'Có khoảng chờ 0,3 giây (REOPEN_DELAY)', w: 6, any: ['reopen_delay', '0.3', '0,3', 'khoảng chờ', 'thời gian chờ', 'chờ một chút', 'delay', 'đếm giờ', 'timer', 'cooldown', 'khoảng nghỉ', 'thời gian nghỉ', 'cho nó nghỉ', 'nghỉ khoảng', 'nghỉ một', 'phần giây', 'phần ba giây', '0.3 giây', 'nửa giây', 'một khoảng', 'khoảng thời gian', 'chờ ngắn'], hint: 'Đọc hai dòng đầu của _on_interaction_requested().' },
          { id: 'why', label: 'Tránh phím E vừa đóng hội thoại lại mở nó', w: 4, any: ['bấm nhầm', 'nhấn dư', 'bấm liên tục', 'nhấn liên tục', 'bấm thêm', 'vô tình', 'lặp lại', 'mở lại ngay', 'lại mở', 'sẽ mở lại', 'mở lại nó', 'mở lại + bấm', 'bật lại', 'đang bấm', 'bấm thừa', 'bấm dư', 'bấm lia', 'bấm nhanh', 'bấm liên tiếp', 'bấm dồn', 'lỡ tay', 'lỡ bấm', 'spam', 'nhấn thừa', 'nhấn nhanh', 'nhấn liên tiếp', 'ngoài ý muốn', 'vô ý', 'tránh mở', 'tránh việc'], hint: 'Người chơi vừa dùng phím nào để đóng hội thoại?' } ],
          model: 'GameplayRoot đặt một khoảng chờ REOPEN_DELAY 0,3 giây. Người chơi đang bấm E liên tục để đọc thoại, không có khoảng chờ thì lần bấm dư sẽ mở lại hội thoại.' },
      ] },
    { id: 'med-v5', level: 'tinh-huong', s: 'hold', q: 'Thêm một màn hình điện thoại trong game: khi mở thì nhân vật đứng yên, không tương tác được, thẻ nhiệm vụ ẩn đi. Em sửa những đâu?',
      points: [
        { id: 'mode', label: 'Dùng một chế độ của ModeController (thêm mới hoặc dùng MENU)', w: 3, any: ['modecontroller', 'thêm chế độ', 'thêm một chế độ', 'thêm mode', 'thêm một mode', 'chế độ mới', 'mode mới', 'mode.phone', 'mode.menu', 'chế độ menu', 'mode menu', 'xin chế độ', 'giữ chế độ', 'enum mode', 'chế độ riêng', 'chế độ điện thoại', 'chế độ phone', 'mode riêng', 'mode điện thoại', 'mode phone', 'enum + thêm', 'enum chế độ', 'thêm + phone', 'giá trị mới'], hint: 'Game khóa điều khiển bằng khái niệm nào?' },
        { id: 'sig', label: 'Màn hình chỉ báo mở/đóng, GameplayRoot nối vào', w: 4, any: ['opened', 'closed', 'phát signal', 'phát tín hiệu', 'chỉ báo', 'báo khi mở', 'báo mở', 'hold_while_open', 'nối signal', 'signal mở', 'signal + mở', 'thông báo mở', 'thông báo khi', 'báo đã mở', 'sự kiện mở', 'báo mình mở', 'báo lúc mở', 'gameplayroot + nghe + mở', 'gameplayroot nối vào', 'gameplayroot kết nối', 'nối hai signal', 'nối vào gameplayroot', 'nối với gameplayroot'], hint: 'Màn hình điện thoại có nên gọi thẳng Player không?' },
        { id: 'keep', label: 'Player, InteractionDetector, QuestHud không phải sửa', w: 3, any: ['không sửa', 'không phải sửa', 'không cần sửa', 'không đụng', 'giữ nguyên', 'không thay đổi', 'không đổi', '_on_mode_changed đã', 'đã có sẵn', 'có sẵn', 'không bị sửa', 'không ảnh hưởng', 'không chỉnh', 'như cũ', 'như ban đầu', 'không cần viết lại', 'không phải viết lại', 'xử lý chung'], hint: 'Phần nào đã làm đúng việc này cho mọi chế độ khác EXPLORE?' },
      ],
      wrong: [{ any: ['điện thoại tự khóa', 'truyền player vào', 'thì điện thoại gọi thẳng player', 'thì điện thoại gọi player', 'điện thoại sẽ gọi thẳng player', 'điện thoại sẽ gọi player', 'cho điện thoại gọi thẳng player', 'cho điện thoại gọi player', 'cho màn hình điện thoại gọi', 'để điện thoại gọi player', 'để điện thoại gọi thẳng player', 'cho điện thoại giữ tham chiếu', 'cho màn hình điện thoại giữ tham chiếu', 'để điện thoại giữ tham chiếu', 'em gọi thẳng player'], fix: 'Làm vậy là quay lại kiểu gọi chéo. Màn hình chỉ báo mở và đóng, `GameplayRoot` lo việc khóa.' }],
      model: 'Màn hình điện thoại chỉ phát hai signal opened và closed, giống SignView, màn hình đọc biển báo. Em thêm một chế độ mới vào enum Mode của ModeController, rồi trong GameplayRoot gọi LevelLinks.hold_while_open để giữ chế độ đó từ lúc mở tới lúc đóng. Hàm _on_mode_changed đã khóa người chơi, tắt detector và ẩn thẻ nhiệm vụ cho mọi chế độ khác EXPLORE. Vì vậy Player, InteractionDetector và QuestHud không phải sửa.',
      memo: 'Màn hình báo mở, Mediator lo khóa.',
      follow: [
        { miss: 'keep', q: 'Có phải thêm code khóa vào Player hay QuestHud không? Vì sao?', points: [
          { id: 'no', label: 'Không', w: 4, any: ['không cần', 'không sửa', 'không thêm', 'không ạ', 'dạ không', 'giữ nguyên', 'không phải thêm', 'không phải sửa', 'không phải viết', 'không phải đụng', 'không thầy', 'không viết thêm', 'dạ khỏi', 'khỏi cần', 'khỏi thêm', 'khỏi sửa'], hint: 'Hai class đó có biết về chế độ không?' },
          { id: 'why', label: 'GameplayRoot._on_mode_changed() đã áp cho mọi chế độ khác EXPLORE', w: 6, any: ['_on_mode_changed', 'khác explore', 'mọi chế độ', 'gameplayroot + khóa', 'gameplayroot + tắt', 'mediator + khóa', 'khác với explore', 'mọi mode', 'mediator lo', 'gameplayroot lo', 'gameplayroot xử lý', 'gameplayroot đã xử lý'], hint: 'Nhìn biến exploring trong _on_mode_changed().' } ],
          model: 'Không cần. GameplayRoot có hàm _on_mode_changed, khi chế độ khác EXPLORE thì khóa người chơi, tắt detector và ẩn thẻ nhiệm vụ.' },
        { q: 'Nếu người chơi mở điện thoại đúng lúc đang nói chuyện thì sao?', points: [
          { id: 'refuse', label: 'ModeController từ chối: request() trả false', w: 6, any: ['từ chối', 'false', 'chỉ một chế độ', 'một chế độ', 'request + explore', 'không được mở', 'không mở được', 'không được chấp nhận', 'không được đổi', 'không cho', 'không chịu', 'bị bác', 'không chấp nhận', 'chỉ nhận khi', 'không đổi được', 'không chuyển được', 'bị chặn', 'không thành công', 'request thất bại', 'yêu cầu thất bại'], hint: 'request() chỉ nhận khi đang ở chế độ nào?' },
          { id: 'handle', label: 'Phải xử lý kết quả, ví dụ đóng màn hình lại', w: 4, any: ['đóng lại', 'hide', 'không mở', 'kiểm tra kết quả', 'kiểm tra trước', 'bind_overlay', 'xử lý kết quả', 'is_exploring', 'ẩn màn hình', 'ẩn điện thoại', 'ẩn lại', 'ẩn đi', 'chặn lại', 'chặn không cho', 'check', 'kiểm tra xem', 'phải kiểm tra', 'nên kiểm tra', 'tắt ngay', 'tắt màn hình', 'tắt điện thoại', 'đóng màn hình', 'đóng điện thoại', 'đóng luôn', 'xem kết quả', 'không hiện', 'không cho mở', 'xem giá trị', 'xử lý trường hợp', 'không mở nữa', 'chờ hội thoại', 'đợi hội thoại', 'chờ nói xong', 'đợi nói xong'], hint: 'hold_while_open có xem kết quả của request() không? So với bind_overlay().' } ],
          model: 'ModeController chỉ nhận chế độ mới khi đang EXPLORE nên request trả false. hold_while_open không xem kết quả này, nên phải kiểm tra trước khi mở, hoặc ẩn màn hình lại như bind_overlay làm với bản đồ.' },
      ] },
    { id: 'med-v6', level: 'tinh-huong', s: 'finished', q: 'Một bạn đảo hai dòng: gọi `_record()` trước `modes.release()`. Chuyện gì hỏng, và điều đó nói gì về vai trò của Mediator?',
      points: [
        { id: 'why', label: 'Lúc nhiệm vụ cập nhật, chế độ vẫn là DIALOGUE, chưa về EXPLORE', w: 4, any: ['is_exploring', 'explore', 'vẫn là dialogue', 'vẫn dialogue', 'còn dialogue', 'đang dialogue', 'còn ở dialogue', 'vẫn ở dialogue', 'vẫn đang hội thoại', 'chưa trả chế độ', 'chế độ chưa', 'chưa đổi chế độ', 'vẫn ở chế độ', 'còn ở chế độ', 'mode chưa', 'chưa release', 'chưa về', 'mode còn', 'mode vẫn', 'mode đang', 'chưa trả mode', 'chưa mở khóa', 'còn khóa', 'kẹt ở', 'còn kẹt', 'bị kẹt', 'đang kẹt', 'chưa chuyển', 'chưa được trả', 'chưa kết thúc hội thoại', 'vẫn ở trong hội thoại', 'vẫn trong hội thoại', 'chưa thoát'], hint: '`_on_quest_updated()` kiểm tra điều gì trước khi gọi `_talk()`?' },
        { id: 'eff', label: 'Người kế tiếp (Huy) không nói tiếp', w: 3, any: ['không nói tiếp', 'không nói ngay', 'không tự nói', 'không lên tiếng', 'không bắt chuyện', 'người kế', 'người tiếp theo', 'nhân vật tiếp theo', 'nhân vật kế', 'npc tiếp', 'npc kế', 'thoại kế', 'thoại tiếp theo', 'hội thoại tiếp theo', 'hội thoại mới + không', 'huy không', 'huy sẽ không', 'huy + bỏ qua', 'huy + im', 'huy + không bật', 'huy + không lên', 'huy + không mở', 'huy + không chạy', 'huy + không nói', 'huy + không tự', 'thoại + bị bỏ qua', 'thoại sau + không', 'huy + không', 'cuộc thoại tiếp', 'đoạn thoại tiếp', 'thoại kế tiếp', 'không tự động', 'không chạy tiếp', 'không tiếp tục', 'thoại không mở', 'thoại + không bật'], hint: 'Sau khi An trao thẻ sinh viên, ai phải nói tiếp?' },
        { id: 'role', label: 'Thứ tự phối hợp là luật chỉ Mediator biết', w: 3, any: ['thứ tự', 'trình tự', 'logic phối hợp', 'luật phối hợp', 'cách phối hợp', 'chỉ mediator biết', 'chỉ gameplayroot biết', 'trước sau', 'cái nào trước cái nào sau', 'ai trước ai sau', 'để ở mediator', 'nằm ở mediator', 'thuộc về mediator', 'mediator biết', 'mediator giữ', 'không class nào biết', 'không thuộc về'], hint: 'QuestTracker và ModeController có biết phải chạy theo thứ tự nào không?' },
      ],
      wrong: [{ any: ['không có gì hỏng', 'không hỏng gì', 'thứ tự không quan trọng', 'kết quả như nhau', 'không ảnh hưởng gì', 'không ảnh hưởng đâu', 'không ảnh hưởng tới game', 'dạ không sao', 'thì không sao', 'cũng không sao', 'game vẫn chạy bình thường', 'mọi thứ vẫn chạy bình thường', 'game vẫn chạy như cũ', 'gọi cái nào trước cũng được'], fix: 'Có hỏng: `_record()` có thể làm nhiệm vụ sang bước mới ngay trong lời gọi đó, khi chế độ vẫn là DIALOGUE.' }],
      model: 'Signal của Godot mặc định chạy ngay trong lời gọi. Nếu ghi sự kiện trước, QuestTracker phát quest_updated khi chế độ vẫn là DIALOGUE. Hàm _on_quest_updated chỉ mở cuộc thoại kế khi is_exploring đúng, nên nó bỏ qua: An trao thẻ xong thì Huy không nói tiếp, người chơi phải tự tới bắt chuyện. Từng class vẫn đúng, chỉ sai thứ tự. Thứ tự đó là luật phối hợp, không thuộc QuestTracker hay ModeController, nên nằm ở Mediator.',
      memo: 'Trả chế độ trước, ghi nhiệm vụ sau.',
      follow: [
        { miss: 'role', q: 'Tại sao không để QuestTracker tự kiểm tra chế độ rồi tự chờ?', points: [
          { id: 'dep', label: 'QuestTracker sẽ phụ thuộc ModeController, mất tính độc lập', w: 6, any: ['phụ thuộc', 'phải biết modecontroller', 'biết modecontroller', 'biết về chế độ', 'biết chế độ', 'coupling', 'ràng buộc', 'gọi chéo', 'dính nhau', 'dính vào', 'dính tới', 'dính với', 'lại dính', 'bị dính', 'cầm modecontroller', 'giữ modecontroller', 'phải biết tới', 'phải biết mode', 'hỏi + mode', 'tham chiếu tới', 'tham chiếu modecontroller', 'gắn với nhau', 'gắn với mode', 'chuyện của giao diện'], hint: 'QuestTracker sẽ phải biết thêm class nào?' },
          { id: 'reuse', label: 'Server và test cũng dùng QuestTracker, nơi không có chế độ', w: 4, any: ['server', 'test', 'kiểm thử', 'dùng lại', 'tái sử dụng', 'không có chế độ', 'độc lập', 'máy chủ', 'dùng chung'], hint: 'QuestTracker còn chạy ở đâu ngoài client?' } ],
          model: 'Khi đó QuestTracker phụ thuộc vào ModeController. Trong khi QuestTracker còn được dùng lại ở server và chạy trong test, nơi không có chế độ điều khiển nào.' },
        { q: 'Em làm gì để lần sau không ai vô tình đảo lại?', points: [
          { id: 'test', label: 'Có test cho luồng An trao thẻ rồi Huy nói tiếp', w: 6, any: ['test', 'kiểm thử', 'kiểm tra tự động'], hint: 'Cái gì tự động báo khi hành vi đổi?' },
          { id: 'doc', label: 'Ghi chú lý do của thứ tự tại chỗ', w: 4, any: ['chú thích', 'comment', 'ghi chú', 'giải thích lý do', 'tài liệu', 'ghi lý do', 'ghi rõ', 'ghi lại', 'viết rõ', 'dòng giải thích', 'viết giải thích', 'giải thích ngay', 'giải thích vì sao'], hint: 'Người đọc code biết lý do bằng cách nào?' } ],
          model: 'Đồ án có bộ test orientation_quest_test kiểm tra đúng luồng An trao thẻ rồi Huy nói tiếp, nên đảo dòng là test đỏ. Em sẽ thêm chú thích giải thích lý do của thứ tự ngay tại đó.' },
      ] },
    { id: 'med-v7', level: 'phan-bien', kind: 'bay', s: 'colleague', q: 'Trong sách, mỗi thành viên giữ sẵn Mediator để gọi. Còn trong game, bộ dò phím E chỉ phát signal và không biết `GameplayRoot` là ai. Vậy đây là Observer, đâu phải Mediator?',
      points: [
        { id: 'diff', label: 'Thừa nhận khác bản chuẩn: signal thay cho tham chiếu', w: 3, any: ['thay cho tham chiếu', 'có khác', 'khác bản trong sách', 'khác một chút', 'khác chút', 'hơi khác', 'thay vì giữ', 'không giữ sẵn', 'không có interface', 'chỉ phát signal', 'chỉ bấm chuông', 'thay vì giữ tham chiếu', 'không giữ tham chiếu', 'thay tham chiếu', 'signal thay', 'khác bản chuẩn', 'khác bản gốc', 'khác gof', 'khác với gof', 'khác cấu trúc', 'biến thể', 'bản chuẩn', 'bản gốc', 'bản cổ điển', 'gof + tham chiếu', 'gof + chuẩn', 'không giống hệt', 'không giống sách', 'không giống trong sách', 'không giống gof', 'không giống bản', 'không y hệt', 'khác sách', 'khác với sách', 'khác trong sách', 'khác lý thuyết', 'cải biên', 'biến tấu', 'trong sách + không', 'đúng về hình thức', 'thay biến', 'thay bằng signal', 'không có biến mediator', 'bản trong sách', 'cài khác', 'cách cài'], hint: 'So với bản trong sách, chỗ nào khác?' },
        { id: 'logic', label: 'GameplayRoot giữ luật phối hợp và ra quyết định', w: 4, any: ['logic phối hợp', 'luật phối hợp', 'ra quyết định', 'quyết định bước', 'quyết định ai', 'quyết định làm', 'gameplayroot quyết định', 'gameplayroot điều phối', 'gameplayroot + thứ tự', 'gameplayroot + điều phối', 'gameplayroot + quyết định', 'bước tiếp theo', 'ai làm gì', 'sắp xếp', 'gameplayroot + rồi mới', 'gameplayroot + luật', 'gameplayroot + ra lệnh', 'gameplayroot + chọn thoại', 'phán ai', 'phán xem', 'toàn bộ quyết định', 'mọi quyết định', 'nơi quyết định', 'gameplayroot + quy tắc', 'quy tắc phối hợp', 'giữ quy tắc', 'gameplayroot + hỏi', 'gameplayroot + trước', 'logic tương tác', 'xử lý logic'], hint: 'Sau khi nhận tin, GameplayRoot làm gì mà một observer thường không làm?' },
        { id: 'both', label: 'Observer là cách truyền tin; hai pattern kết hợp', w: 3, any: ['phương tiện', 'chuông', 'truyền tin', 'đưa tin', 'báo tin', 'kết hợp', 'cả hai', 'dùng chung', 'đi cùng nhau', 'cách liên lạc', 'kênh', 'cơ chế truyền', 'mượn observer', 'dựa trên observer', 'trên observer', 'dùng observer', 'đường dây', 'đường truyền', 'signal chỉ là', 'cách nghe', 'để nghe', 'observer là phần', 'observer chỉ lo', 'observer lo', 'giao tiếp'], hint: 'Observer lo phần nào, Mediator lo phần nào?' },
      ],
      wrong: [{ any: ['là observer chứ không phải mediator', 'đây đúng là observer', 'nó đúng là observer', 'dạ đúng là observer ạ', 'vâng đúng là observer ạ', 'thưa thầy đúng là observer ạ', 'đây chỉ là observer', 'nó chỉ là observer', 'chỉ là observer thôi', 'đây không phải mediator', 'nó không phải mediator', 'đây không phải là mediator', 'nó không phải là mediator', 'nên không phải mediator', 'nên không còn là mediator', 'nhóm em nhầm', 'em nhầm ạ'], fix: 'Đừng nhượng bộ quá nhanh. Cách báo tin là Observer, nhưng nơi **quyết định** ai làm gì là `GameplayRoot`, và đó là Mediator.' },
        { any: ['observer quyết định', 'observer giữ quy tắc', 'observer giữ luật', 'observer thì giữ', 'observer thì quyết định', 'mediator chỉ đưa tin', 'mediator đưa tin', 'mediator chỉ báo tin', 'mediator chỉ lo đưa tin'], fix: 'Ngược lại: Observer đưa tin, Mediator quyết định.' }],
      model: 'Thưa thầy, đúng là có khác bản trong sách: các thành viên phát signal thay vì giữ sẵn Mediator để gọi. Nhưng signal chỉ lo đưa tin, đó là phần của Observer. Điều làm nên Mediator là GameplayRoot giữ luật phối hợp. Nghe tin xong, nó hỏi xem nhiệm vụ có lời thoại riêng không rồi mới mở hội thoại. Nói xong, nó cho người chơi đi lại trước, sau đó mới ghi nhận nhiệm vụ. Vậy hai pattern kết hợp với nhau: Observer đưa tin, Mediator quyết định.',
      memo: 'Observer đưa tin, Mediator quyết định.',
      follow: [
        { miss: 'logic', q: 'Em chỉ ra một chỗ GameplayRoot quyết định, chứ không chỉ chuyển tin?', points: [
          { id: 'where', label: 'Lúc chọn lời thoại, hoặc lúc hội thoại kết thúc', w: 6, any: ['_on_interaction_requested', '_on_dialogue_finished', '_on_mode_changed', '_on_quest_updated', '_talk', 'chọn lời thoại', 'chọn thoại', 'coi quest', 'xem quest', 'hỏi quest', 'hỏi nhiệm vụ', 'thoại riêng', 'chọn câu', 'chọn lời', 'thoại nào', 'kiểm tra nhiệm vụ', 'lời thoại nhiệm vụ', 'chọn hội thoại', 'hội thoại kết thúc', 'kết thúc hội thoại', 'nói xong'], hint: 'Người chơi vừa nhấn E. GameplayRoot phải chọn gì trước khi mở hội thoại?' },
          { id: 'what', label: 'Nói quyết định đó là gì', w: 4, any: ['mặc định', 'nhiệm vụ', 'null', 'thứ tự', 'trả chế độ', 'không có thoại', 'explore', 'khóa di chuyển', 'khóa người chơi', 'khóa điều khiển', 'câu chào', 'lời chào', 'trả mode', 'trước rồi mới'], hint: 'Nếu nhiệm vụ không có lời thoại thì sao?' } ],
          model: 'Lúc người chơi nhấn E, GameplayRoot chọn lời thoại. Nó hỏi QuestTracker xem nhiệm vụ có lời thoại riêng cho người này không. Không có thì dùng lời thoại mặc định.' },
        { q: 'Dùng signal thay cho tham chiếu thì được gì và mất gì?', points: [
          { id: 'gain', label: 'Được: Colleague độc lập, test riêng được', w: 5, any: ['độc lập', 'test', 'kiểm thử', 'dùng lại', 'tái sử dụng', 'không phụ thuộc', 'loose coupling', 'lỏng lẻo', 'ghép lỏng', 'ghép nối lỏng', 'ràng buộc lỏng', 'kết nối lỏng', 'liên kết lỏng', 'giảm coupling', 'không dính', 'xài lại', 'không biết mediator', 'không cần biết mediator', 'tách rời', 'tách biệt', 'giảm phụ thuộc', 'giảm ràng buộc', 'giảm sự phụ thuộc', 'không cần khai báo', 'kiểm tra riêng', 'riêng lẻ', 'dùng ở scene khác', 'dùng ở nơi khác', 'sử dụng ở', 'sử dụng lại'], hint: 'DialogueRunner có chạy được mà không có GameplayRoot không?' },
          { id: 'loss', label: 'Mất: khó lần theo luồng, quên nối thì im lặng', w: 5, any: ['khó theo dõi', 'khó lần', 'khó dò', 'khó debug', 'khó tìm', 'quên nối', 'quên connect', 'im lặng', 'không báo lỗi', 'thứ tự nối', 'ngắt kết nối', 'nối trùng', 'nối hai lần', 'im re', 'không biết tin', 'không biết ai nghe', 'không thấy ai nghe', 'lỡ quên', 'mò lỗi', 'mò bug', 'khó đọc', 'khó thấy', 'khó nhìn', 'không có lỗi', 'không thấy lỗi', 'không cảnh báo', 'không có cảnh báo', 'khó biết', 'khó hình dung', 'khó hiểu', 'phải tìm', 'bỏ sót', 'không phản ứng', 'không có phản ứng', 'chưa kết nối', 'quên kết nối'], hint: 'Nếu quên connect thì có báo lỗi không?' } ],
          wrong: [{ any: ['dễ theo dõi', 'dễ debug', 'dễ lần theo', 'sẽ báo lỗi', 'báo lỗi ngay', 'mất là colleague độc lập', 'được là khó'], fix: 'Ngược lại: được là các bên độc lập, mất là khó lần theo luồng và quên nối signal thì không báo lỗi.' }],
          model: 'Được: Colleague độc lập, test riêng được. Mất: đọc Colleague không thấy ai nghe nên khó lần theo luồng, và quên nối signal thì không báo lỗi, chỉ im lặng.' },
      ] },
    { id: 'med-v8', level: 'phan-bien', s: 'doc', q: 'Chú thích của lớp yêu cầu dưới khoảng 150 dòng, mà `GameplayRoot` đã 348 dòng. Đây có phải God object không? Em bảo vệ thế nào?',
      points: [
        { id: 'admit', label: 'Thừa nhận đã vượt mức, là rủi ro thật', w: 3, any: ['vượt', 'thừa nhận', 'đúng là', 'hạn chế', 'phình', 'quá giới hạn', 'gấp đôi', 'rủi ro', 'nhược điểm', '348 + mức', 'dài hơn mức', 'dài hơn quy định', 'dài quá', 'quá dài', 'quá mức', 'em nhận', 'em công nhận', 'em đồng ý', 'không chối', 'bị lố', 'lố mức', 'nhiều hơn mục tiêu', 'nhiều hơn mức', 'quá nhiều dòng', 'quá lớn'], hint: 'Con số 348 có đúng không? Báo cáo của em nói gì về nó?' },
        { id: 'rules', label: 'Luật nghiệp vụ phần lớn vẫn ở class khác', w: 4, any: ['luật nhiệm vụ', 'luật chơi', 'luật + questtracker', 'luật + modecontroller', 'luật + gatecheckpoint', 'luật + colleague', 'luật nghiệp vụ', 'nghiệp vụ', 'chỉ điều phối', 'chỉ phối hợp', 'chủ yếu điều phối', 'chủ yếu là điều phối', 'chủ yếu phối hợp', 'chủ yếu là nối', 'không tự tính', 'không tự xử lý', 'luật + nằm ở', 'luật + class khác', 'luật + class riêng', 'chuyên trách', 'chỉ gọi', 'chủ yếu là gọi', 'chủ yếu là sắp', 'gọi sang lớp khác', 'gọi sang class khác', 'gọi lớp khác', 'do questtracker', 'do modecontroller', 'questtracker quyết định', 'questtracker giữ', 'questtracker lo', 'logic + questtracker', 'giao cho lớp', 'giao cho class'], hint: 'God object làm hết mọi việc. Luật nhiệm vụ, luật hội thoại đang nằm ở đâu?' },
        { id: 'split', label: 'Đã tách LevelLinks, GuidanceWiring và sẽ tách tiếp', w: 3, any: ['levellinks', 'guidancewiring', 'level_links', 'guidance_wiring', 'tách', 'chia nhỏ', 'wiring', 'nhiều mediator', 'bứng', 'ra một lớp', 'ra lớp', 'ra class', 'ra một class'], hint: 'Nhóm đã làm gì để giảm kích thước?' },
      ],
      wrong: [{ any: ['348 dòng là bình thường', 'không có hạn chế', 'chú thích sai', 'comment sai', 'không cần tách', 'không phải vấn đề đâu', 'không phải vấn đề gì', 'không phải là vấn đề', 'không có vấn đề gì', 'số dòng không quan trọng đâu', 'số dòng không quan trọng gì'], fix: 'Đừng gạt đi. Chính nhóm đặt ra mức đó và báo cáo cũng nêu đây là đánh đổi. Hãy thừa nhận, khoanh vùng, rồi nêu hướng tách.' }],
      model: 'Đúng là lớp đã vượt mức nhóm tự đặt ra, và báo cáo có nêu hạn chế này. Nhưng em cho là nó chưa thành God object, vì công việc chủ yếu là điều phối: luật nhiệm vụ nằm ở QuestTracker, luật chế độ ở ModeController, luật kiểm tra thẻ ở cổng nằm trong GateCheckpoint. Nhóm đã tách phần giữ kết nối sang LevelLinks và phần chỉ đường sang GuidanceWiring. Nếu thêm tính năng, em sẽ tách tiếp phần hội thoại hoặc phần gắn màn chơi ra lớp riêng trước.',
      memo: 'Nhận con số, chỉ chỗ luật nằm, nêu cách tách.',
      follow: [
        { miss: 'rules', q: 'Theo em, điểm nào phân biệt một Mediator lớn với một God object?', points: [
          { id: 'med', label: 'Mediator chỉ giữ luật phối hợp', w: 5, any: ['chỉ phối hợp', 'chỉ điều phối', 'luật phối hợp', 'logic phối hợp', 'chỉ gọi', 'giao việc', 'ủy quyền', 'giao cho', 'sai người khác', 'người khác làm', 'class khác làm', 'chỉ sai', 'chỉ sắp', 'sắp thứ tự', 'chỉ ra lệnh', 'chủ yếu là gọi', 'ai làm trước', 'ai trước ai sau', 'điều phối', 'gọi lớp khác', 'gọi class khác', 'gọi các lớp khác', 'gọi các class khác', 'chỉ kết nối'], hint: 'Mediator tự làm hay giao việc?' },
          { id: 'god', label: 'God object tự làm luôn việc của các class khác', w: 5, any: ['làm hết', 'tự làm', 'ôm hết', 'ôm cả', 'mọi việc', 'nhiều trách nhiệm', 'chứa cả luật', 'chứa luôn', 'srp', 'single responsibility', 'tự tay', 'tự tính', 'làm tuốt', 'làm luôn', 'giành việc', 'ôm việc', 'ôm luôn', 'việc của class khác', 'việc của các class', 'lý do để sửa', 'lý do để phải sửa', 'nhiều lý do', 'tự xử lý', 'chứa nghiệp vụ', 'chứa logic', 'chứa dữ liệu', 'biết tất cả', 'làm tất cả', 'làm mọi', 'quá nhiều trách nhiệm', 'quá nhiều chức năng'], hint: 'Trách nhiệm của các class khác đi đâu?' } ],
          swap: 'Bạn đang nói ngược. Mediator chỉ giữ quy tắc phối hợp và giao việc. God object mới ôm luôn việc của các class khác.',
          sides: [{ name: ['mediator'], says: ['chỉ điều phối', 'chỉ phối hợp', 'chỉ gọi', 'chỉ giao', 'giao việc', 'chỉ giữ luật', 'chỉ giữ quy tắc', 'chỉ ra lệnh', 'chỉ sắp'] }, { name: ['god object'], says: ['ôm hết', 'ôm luôn', 'làm hết', 'tự làm', 'làm luôn', 'làm tất cả', 'tự xử lý', 'mọi việc', 'chứa luôn', 'chứa cả luật'] }],
          model: 'Mediator chỉ giữ luật phối hợp và giao việc cho Colleague. God object thì ôm hết: chứa luôn luật và dữ liệu của các class khác, vi phạm SRP.' },
        { q: 'Em nói luật chơi nằm ở class khác. Vậy allow_student_activity() trong GameplayRoot là gì?', points: [
          { id: 'yes', label: 'Thừa nhận đó là một luật chơi nằm sai chỗ', w: 5, any: ['là một luật', 'là luật', 'đúng là luật', 'luật chơi', 'thừa nhận', 'ngoại lệ', 'chưa đúng chỗ', 'sai chỗ', 'lọt vào', 'thầy nói đúng', 'là rule', 'rule của', 'luật của game', 'bắt trúng', 'chưa sạch', 'em nhận', 'thầy đúng', 'không nên nằm', 'không phải phối hợp', 'quy định của', 'điều kiện của', 'không đúng nơi', 'không đúng chỗ', 'chưa hợp lý', 'xin nhận'], hint: 'Hàm đó quyết định điều gì?' },
          { id: 'move', label: 'Nên chuyển ra class khác', w: 5, any: ['tách', 'đưa ra', 'đưa sang', 'class riêng', 'lớp riêng', 'sang questtracker', 'vào questtracker', 'qua questtracker', 'về questtracker', 'dời sang', 'dời qua', 'dời ra', 'bứng', 'qua một class', 'sang một class', 'sang class', 'dọn ra', 'dọn qua', 'dọn sang', 'dọn nó', 'đẩy ra', 'đẩy qua', 'đẩy sang', 'đẩy câu', 'chuyển sang', 'chuyển ra', 'chuyển nó', 'chuyển hàm', 'chuyển phần', 'chuyển qua', 'chuyển luật', 'chuyển logic', 'chuyển về', 'nó sang', 'đưa nó', 'phải nằm trong', 'phải nằm ở', 'nên nằm ở', 'nên nằm trong', 'để ở questtracker'], hint: 'Nên đặt nó ở đâu?' } ],
          model: 'Thầy nói đúng, đó là một luật chơi: đang ở bước nhận thẻ sinh viên thì chưa được vào khu khác hay chơi minigame. Nó trái với chú thích của lớp. Em sẽ chuyển phần quyết định sang một lớp riêng, GameplayRoot chỉ hiện lời nhắc.' },
        { q: 'Vậy GameShell 778 dòng thì sao? Game có tới hai Mediator à?', points: [
          { id: 'two', label: 'Đúng là có hai gốc, phạm vi khác nhau', w: 6, any: ['hai gốc', 'hai composition root', 'phạm vi khác', 'phạm vi', 'khung', 'shell', 'đăng nhập', 'menu', 'tầng ngoài', 'lo mạng', 'phần mạng', 'như mạng', 'kết nối mạng', 'login', 'hai tầng', 'khác tầng', 'mỗi cái một', 'trong màn chơi', 'bên ngoài + bên trong', 'toàn ứng dụng', 'toàn bộ ứng dụng', 'cấp ứng dụng', 'hai phạm vi'], hint: 'GameShell lo những màn hình và kết nối nào?' },
          { id: 'pd', label: 'Quyết định PD-089 còn Proposed; cần tách tiếp', w: 4, any: ['pd 089', 'pd089', 'proposed', 'chưa duyệt', 'đề xuất', 'chưa chấp nhận', 'chưa được chấp nhận', 'tách', 'wiring', 'bứng', 'chưa chốt', 'mới đề xuất', 'chưa chính thức', 'chưa được duyệt', 'chia ra', 'chia nhỏ'], hint: 'Tài liệu quyết định thiết kế ghi trạng thái gì?' } ],
          model: 'Có hai gốc với phạm vi khác nhau: GameShell lo khung ngoài như mạng, đăng nhập, menu; GameplayRoot lo phần chơi trong màn. Ghi nhận này là PD-089, còn ở trạng thái Proposed, và GameShell cũng cần tách tiếp.' },
      ] },
  ],

  cheat: {
    say: 'Một lần nói chuyện với NPC cần nhiều hệ thống phối hợp đúng thứ tự. Mỗi hệ thống chỉ phát signal, `GameplayRoot` nghe và quyết định bước tiếp theo.',
    keys: ['`interaction_requested` → `dialogue_for()` → `_talk()`', '`finished` → `modes.release()` → `_record(TALKED_TO)`', 'Signal là Observer (đưa tin), `GameplayRoot` là Mediator (quyết định)'],
    admit: '348 dòng so với mức khoảng 150; `allow_student_activity()` là luật chơi còn nằm trong Mediator (đang ở bước nhận thẻ sinh viên thì chưa được chơi minigame); `DialogueBox` gọi thẳng `DialogueRunner`.',
    trap: '“Các bên chỉ phát signal thì đây là Observer chứ?” → Phần đưa tin đúng là Observer. Nhưng `GameplayRoot` giữ quy tắc và quyết định bước tiếp theo, nên nó là Mediator.',
  },
};
