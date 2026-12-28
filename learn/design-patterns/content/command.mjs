const B = 'game/scripts/minigames/basketball/';
const IN = B + 'input/intent.gd';
const SM = B + 'net/server_match.gd';
const MC = B + 'net/match_client.gd';
const SIM = B + 'core/match_sim.gd';
const VS = B + 'view/versus_screen.gd';

export default {
  id: 'command',
  name: 'Command',
  group: 'Behavioral',
  level: 'Một phần',
  report: '7.2.9',
  where: 'Ý định điều khiển trong trận bóng rổ 1v1',
  allow: ['execute', 'undo', 'ConcreteCommand'],
  one: 'Biến một yêu cầu thành một object, để cất lại, xếp hàng, gửi đi, chạy sau hoặc hoàn tác được.',
  ask: 'Một lời gọi hàm chạy xong là mất. Làm sao giữ nó lại để dùng sau?',

  snippets: {
    codec: { file: IN, start: 41, end: 51, has: 'The Intent in 24 bits', title: 'Intent: đóng gói thành số nguyên và giải mã lại' },
    sources: { file: VS, start: 300, end: 303, has: 'var intents: Array[Intent]', title: 'VersusScreen: trận với máy, hỏi từng nguồn rồi gọi step()' },
    advance: { file: MC, start: 140, end: 155, has: 'if my_seat >= 0', title: 'MatchClient.advance(): đánh số, cất lại, gửi đi' },
    input: { file: SM, start: 198, end: 218, has: 'func input', title: 'ServerMatch.input(): giải mã, bỏ trùng, xếp hàng' },
    tick: { file: SM, start: 222, end: 228, has: 'func tick', title: 'ServerMatch.tick(): mỗi ghế một Intent, rồi gọi step()' },
    action: { file: SIM, start: 620, end: 633, has: 'func _start_action', title: 'MatchSim._start_action(): bên nhận tự hiểu từng nút' },
    replay: { file: MC, start: 181, end: 187, has: 'newest state from the server', title: 'MatchClient._show(): bỏ lệnh đã xử lý, dự đoán lại phần còn lại' },
  },

  stage1: {
    problem: {
      story: 'App chỉnh ảnh có nút “Tăng sáng”, một mục menu và một phím tắt cùng làm việc đó. Cả ba gọi thẳng `photo.addBrightness(10)`. Rồi người dùng đòi nút Hoàn tác. Lời gọi hàm chạy xong là mất, không ai biết vừa làm gì để mà đảo lại.',
      pains: [
        'Nút bấm gọi thẳng bức ảnh. Vì vậy `Toolbar` phải biết rõ class `Photo` và từng phương thức của nó.',
        'Muốn nút làm việc khác, hoặc muốn thêm thao tác mới, bạn phải mở `Toolbar` ra sửa.',
        'Lời gọi hàm chạy xong là mất. Không còn gì để hoàn tác, để xếp hàng hay để chạy lại.',
      ],
      before: `class Toolbar {
  Photo photo;

  void onClick(String button) {
    if (button.equals("brighten")) photo.addBrightness(10);
    if (button.equals("rotate")) photo.rotate(90);
    if (button.equals("undo")) {
      // vừa rồi bấm gì? không ai nhớ
    }
  }
}`,
    },
    idea: [
      'Biến **yêu cầu** thành một đối tượng, gọi là lệnh. Đối tượng thì cất lại được, còn lời gọi hàm thì không.',
      'Mọi lệnh theo chung một interface. Trong đó có `execute()`, nghĩa là “làm đi”. Cần hoàn tác thì thêm `undo()`, nghĩa là “trả lại”.',
      'Mỗi lệnh giữ sẵn đối tượng sẽ làm việc thật, gọi là **Receiver**. Lệnh cũng giữ các con số cần dùng, ví dụ tăng bao nhiêu.',
      'Bên giữ lệnh và cho lệnh chạy gọi là **Invoker**. Nó chỉ gọi `execute()`, không cần biết trong lệnh có gì.',
    ],
    analogy: {
      text: 'Bạn điền đơn xin bảng điểm và nộp ở quầy một cửa. Cán bộ quầy xếp đơn vào chồng rồi chuyển đi, không cần biết cách in bảng điểm. Đơn có thể chờ, có thể chuyển phòng, và còn lưu lại để tra.',
      map: [['Tờ đơn đã điền', 'Command'], ['Cán bộ quầy một cửa', 'Invoker'], ['Phòng đào tạo in bảng điểm', 'Receiver'], ['Bạn, người điền đơn', 'Client']],
    },
    after: `interface EditCommand { void execute(); void undo(); }

class BrightenCommand implements EditCommand {   // ConcreteCommand
  private Photo photo; private int step, before;
  BrightenCommand(Photo p, int s) { photo = p; step = s; }
  public void execute() {
    before = photo.getBrightness();              // nhớ giá trị cũ
    photo.setBrightness(before + step);
  }
  public void undo() { photo.setBrightness(before); }
}

class EditHistory {                              // Invoker
  private Deque<EditCommand> done = new ArrayDeque<>();
  void run(EditCommand c) { c.execute(); done.push(c); }
  void undoLast() { if (!done.isEmpty()) done.pop().undo(); }
}`,
    afterNote: 'Muốn thêm “Xoay ảnh” thì viết thêm class `RotateCommand`. `EditHistory` không phải sửa dòng nào. Mỗi lần bấm nút phải tạo một lệnh mới. Nhờ vậy mỗi lệnh nhớ đúng số cũ của riêng nó.',
    uml: {
      nodes: [
        { id: 'inv', kind: 'class', role: 'Invoker', name: 'EditHistory', members: ['- done: Deque', '+ run(c)', '+ undoLast()'], x: 0, y: 0, tip: 'Người giữ chồng phiếu. Nó quyết định khi nào lệnh chạy, rồi cất lệnh lại. Nó chỉ biết EditCommand, không biết Photo.' },
        { id: 'cmd', kind: 'interface', role: 'Command', name: 'EditCommand', members: ['+ execute()', '+ undo()'], x: 2, y: 0, tip: 'Mẫu phiếu chung. Lệnh nào cũng có execute(), nên Invoker cho chạy được mà không cần hiểu bên trong.' },
        { id: 'con', kind: 'class', role: 'ConcreteCommand', name: 'BrightenCommand', members: ['- photo: Photo', '- step, before', '+ execute()', '+ undo()'], x: 2, y: 1, tip: 'Một tờ phiếu cụ thể. Nó nhớ chỉnh ảnh nào, tăng bao nhiêu, và độ sáng cũ để còn trả lại.' },
        { id: 'rec', kind: 'class', role: 'Receiver', name: 'Photo', members: ['+ getBrightness()', '+ setBrightness(v)'], x: 0, y: 2, tip: 'Bức ảnh, nơi việc thật xảy ra. Nó không biết gì về lệnh hay nút bấm.' },
        { id: 'cli', kind: 'class', role: 'Client', name: 'EditorScreen', members: ['+ onBrightenClick()'], x: 2, y: 2, tip: 'Người viết phiếu. Nó tạo lệnh, cho lệnh biết ảnh nào, rồi đưa lệnh cho EditHistory. Dây nối tới EditHistory và Photo được lược đi cho dễ nhìn.' },
      ],
      edges: [
        { from: 'inv', to: 'cmd', kind: 'aggregate', label: 'done *', tip: 'Hình thoi nghĩa là “có một”. EditHistory giữ nhiều lệnh (dấu *) trong chồng done. Nhờ chồng này mới hoàn tác được.' },
        { from: 'con', to: 'cmd', kind: 'realize', label: '', tip: 'BrightenCommand theo mẫu EditCommand. Invoker gọi execute() thì code của BrightenCommand chạy, đó là đa hình.' },
        { from: 'con', to: 'rec', kind: 'assoc', label: 'photo', tip: 'Lệnh giữ bức ảnh cần chỉnh. Để ý: dây nối tới Photo đi từ lệnh, không đi từ Invoker.' },
        { from: 'cli', to: 'con', kind: 'depend', label: 'tạo', tip: 'Client gọi new để tạo lệnh, và đưa bức ảnh vào lúc tạo.' },
      ],
    },
    seq: {
      title: 'Tăng sáng rồi hoàn tác',
      actors: [{ id: 'cl', name: 'EditorScreen' }, { id: 'c', name: 'BrightenCommand' }, { id: 'i', name: 'EditHistory' }, { id: 'r', name: 'Photo' }],
      steps: [
        { from: 'cl', to: 'c', msg: 'new BrightenCommand(photo, 10)', text: 'Người dùng bấm Tăng sáng. Màn hình tạo một lệnh và cho nó biết ảnh nào. Lúc này ảnh chưa đổi.' },
        { from: 'cl', to: 'i', msg: 'run(command)', text: 'Màn hình đưa lệnh cho EditHistory, bên giữ lệnh (Invoker).' },
        { from: 'i', to: 'c', msg: 'execute()', text: 'EditHistory chỉ nói “làm đi”. Nó không biết lệnh sẽ làm gì.' },
        { from: 'c', to: 'r', msg: 'setBrightness(60)', text: 'Lệnh ghi lại độ sáng cũ là 50. Sau đó nó mới nhờ bức ảnh (Receiver) đổi thành 60.' },
        { from: 'i', to: 'i', msg: 'done.push(command)', text: 'Chạy xong, lệnh được đặt lên chồng done. Lệnh là đối tượng nên mới cất được như vậy.' },
        { from: 'cl', to: 'i', msg: 'undoLast()', text: 'Người dùng bấm Hoàn tác. EditHistory lấy lệnh nằm trên cùng ra.' },
        { from: 'i', to: 'c', msg: 'undo()', text: 'EditHistory chỉ nói “trả lại đi”. Nó vẫn không cần biết đó là lệnh gì.' },
        { from: 'c', to: 'r', msg: 'setBrightness(50)', text: 'Lệnh nhớ số cũ là 50, nên đặt ảnh về 50.' },
      ],
    },
    principles: [
      ['Loose coupling', 'Bên phát yêu cầu không biết ai làm và làm thế nào.'],
      ['Program to an interface', 'Invoker chỉ biết interface lệnh, không biết lệnh cụ thể (gần với DIP).'],
      ['Open/Closed', 'Thêm thao tác bằng class lệnh mới, không sửa Invoker.'],
      ['Encapsulation', 'Hành động, tham số và bên nhận được gói chung trong một đối tượng.'],
    ],
    pros: ['Lệnh cất lại được, nên xếp hàng, gửi đi hoặc để chạy sau đều được.', 'Làm được hoàn tác, và ghi được nhật ký những việc đã làm.', 'Gộp nhiều lệnh thành một lệnh lớn được. Lệnh lớn đó gọi là macro command.'],
    cons: ['Mỗi thao tác là một class, nên số class tăng nhanh.', 'Nút không gọi thẳng việc cần làm nữa. Muốn biết nút làm gì thì phải mở thêm class lệnh.', '`undo()` không tự nhiên mà đúng. Lệnh phải nhớ số cũ, hoặc phải có một thao tác ngược lại thật sự.'],
    avoid: 'Việc làm ngay, không cần cất lại và không cần hoàn tác. Nút nào làm việc gì cũng đã cố định. Khi đó gọi hàm trực tiếp dễ đọc hơn.',
    recall: [
      ['Trong chuyện chỉnh ảnh, ai là Invoker, đâu là Command, đâu là Receiver?', 'Nam giữ phiếu và bảo “làm đi”, đó là Invoker. Tờ phiếu là Command. Bức ảnh là Receiver, nơi việc thật xảy ra. Bạn là người viết phiếu, gọi là Client.'],
      ['Vì sao nói miệng thì không hoàn tác được, còn có phiếu thì được?', 'Nói miệng giống gọi hàm: làm xong là mất. Tờ phiếu là một object nên vẫn còn đó, và trên phiếu có ghi số cũ để trả lại.'],
    ],
    feynman: {
      q: 'Giải thích Command cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng app chỉnh ảnh). Nói rõ: yêu cầu được ghi vào đâu, ai giữ nó, ai làm thật, và nhờ vậy được thêm điều gì.',
      points: [
        { id: 'obj', label: 'Yêu cầu được ghi thành một vật cầm được', w: 4, any: ['tờ giấy', 'tờ đơn', 'phiếu', 'lá đơn', 'điền đơn', 'viết đơn', 'đơn hàng', 'giấy', 'ghi lại', 'ghi vào', 'ghi ra', 'viết vào', 'viết ra', 'tin nhắn', 'thành đối tượng', 'tấm thẻ', 'tấm vé'], hint: 'Trong ví dụ, yêu cầu nằm trên vật gì?' },
        { id: 'sep', label: 'Người giữ/chuyển khác người làm thật', w: 3, any: ['không cần biết', 'không biết cách', 'người làm', 'người thực hiện', 'người khác làm', 'chuyển cho', 'đưa cho', 'giao cho', 'thợ', 'đầu bếp', 'người nhận'], hint: 'Người chuyển yêu cầu có tự làm việc đó không?' },
        { id: 'gain', label: 'Nhờ vậy chờ được, xếp hàng, lưu hoặc hủy được', w: 3, any: ['xếp hàng', 'chờ được', 'nằm chờ', 'chờ tới', 'chờ đến', 'chờ lượt', 'để đó', 'hàng đợi', 'làm sau', 'lưu lại', 'hủy', 'hoàn tác', 'xem lại', 'tra lại', 'theo thứ tự', 'làm lại', 'lần lượt'], hint: 'Có tờ giấy đó thì làm được gì mà nói miệng không làm được?' },
      ],
      model: 'Tôi mang xe đi sửa. Người tiếp nhận ghi yêu cầu thay nhớt vào một tờ phiếu rồi treo lên bảng. Người đó không cần biết cách thay nhớt. Thợ rảnh thì lấy phiếu xuống làm theo. Nhờ có phiếu, xe chờ được theo thứ tự, và cuối ngày còn xem lại đã làm những gì.',
    },
    cite: [
      { hf: 196, key: 'decouple the requester', note: 'tách bên yêu cầu khỏi bên thực hiện' },
      { hf: 206, key: 'encapsulates a request as an object', note: 'định nghĩa Command' },
      { hf: 207, key: 'binding between an action and a Receiver', note: 'sơ đồ lớp và vai trò' },
      { hf: 214, key: 'null object', note: 'NoCommand, lệnh không làm gì' },
      { hf: 216, key: 'undo() reverses', note: 'thêm undo() vào lệnh' },
      { hf: 227, key: 'command objects that just invoke', note: 'lệnh nên “ngốc”, việc thật ở Receiver' },
      { hf: 228, key: 'job queue', note: 'xếp hàng yêu cầu' },
      { hf: 229, key: 'apply those operations to our checkpoint', note: 'ghi nhật ký và chạy lại từ mốc đã lưu' },
    ],
  },

  stage2: {
    image: { file: 'versus-npc.webp', alt: 'Trận bóng rổ 1v1 giữa người chơi và máy tên Gia Huy', cap: 'Trận với máy: phím của bạn và quyết định của máy đều được ghi thành phiếu. Trận này không qua mạng nên phiếu được đọc ngay.' },
    feature: 'Trong trận bóng rổ 1v1, mỗi nhịp (60 lần mỗi giây) mỗi vận động viên cần một câu trả lời: chạy hướng nào, đang giữ nút gì. Câu trả lời đó là một đối tượng `Intent`. Nó có thể đến từ bàn phím, từ máy, hoặc từ người chơi khác qua mạng.',
    why: 'Trận online cần **cất, đánh số, gửi và dự đoán lại** thao tác của người chơi. Một lời gọi hàm không làm được vậy, một đối tượng thì được. Đây đúng là phần “yêu cầu thành đối tượng” của Command. Phần `execute()` thì game không dùng.',
    roles: [
      { role: 'Command (chỉ dữ liệu)', cls: 'Intent', file: IN, duty: 'Tờ phiếu. Ghi hướng chạy `move`, các nút đang giữ `buttons`, số thứ tự `seq`. Không có `execute()`, không biết Receiver là ai.' },
      { role: 'Bên tạo lệnh (gần với Client)', cls: 'LocalInput', file: B + 'input/local_input.gd', duty: 'Đọc phím hoặc nút cảm ứng rồi tạo `Intent`. Khác Client chuẩn: nó không gắn Receiver vào lệnh.' },
      { role: 'Bên tạo lệnh (máy)', cls: 'AIInput', file: B + 'input/ai_input.gd', duty: 'Tạo `Intent` cho đối thủ do máy điều khiển. Việc suy nghĩ thật nằm trong `BasketballAI.decide()`.' },
      { role: 'Invoker (với máy)', cls: 'VersusScreen', file: VS, duty: 'Màn hình trận đấu. Khi đấu với máy, mỗi nhịp nó lấy `Intent` của hai bên rồi gọi `step()` ngay. Không có hàng đợi.' },
      { role: 'Invoker ở server', cls: 'ServerMatch', file: SM, duty: 'Giữ một hàng đợi cho mỗi ghế. Ghế là chỗ của một vận động viên. Mỗi nhịp nó lấy lệnh ra và gọi `MatchSim.step()`.' },
      { role: 'Invoker ở client', cls: 'MatchClient', file: MC, duty: 'Chạy trên máy người chơi. Nó đánh số lệnh, cất vào `_pending`, rồi gửi lên server. Trong lúc chờ, nó dùng lệnh đã cất để đoán trước vị trí.' },
      { role: 'Receiver', cls: 'MatchSim', file: SIM, duty: 'Trận đấu. Nó đọc `Intent`, tự quyết định nút đó nghĩa là gì, rồi thay đổi trận đấu.' },
    ],
    uml: {
      nodes: [
        { id: 'vs', kind: 'class', role: 'Invoker (với máy)', name: 'VersusScreen', file: VS, members: ['+ inputs: Array', '- _physics_process()'], x: 1, y: 0, tip: 'Màn hình trận đấu. Khi đấu với máy, nó lấy Intent của từng bên rồi gọi sim.step() ngay, không xếp hàng. Báo cáo không kể class này là Invoker.' },
        { id: 'li', kind: 'class', role: 'Tạo lệnh', name: 'LocalInput', file: B + 'input/local_input.gd', members: ['+ intent(sim): Intent'], x: 0, y: 1, tip: 'Mỗi nhịp, đọc bàn phím hoặc nút cảm ứng rồi viết ra một Intent.' },
        { id: 'ai', kind: 'class', role: 'Tạo lệnh', name: 'AIInput', file: B + 'input/ai_input.gd', members: ['+ ai: BasketballAI', '+ intent(sim): Intent'], x: 1, y: 1, tip: 'Viết Intent thay cho máy. Nó cũng có phương thức intent() như LocalInput, nhưng hai class không có class cha chung.' },
        { id: 'it', kind: 'data', role: 'Command (chỉ dữ liệu)', name: 'Intent', file: IN, members: ['+ seq: int', '+ move: Vector2', '+ buttons: int', '+ encode(): int', '+ decode(sequence, packed)'], x: 1, y: 2, tip: 'Tờ phiếu, chỉ có dữ liệu. Nó không có execute() và không giữ MatchSim. Vì vậy chỉ gọi là áp dụng một phần.' },
        { id: 'sim', kind: 'class', role: 'Receiver', name: 'MatchSim', file: SIM, members: ['+ step(intents)', '+ predict(athlete, intents)', '- _start_action()'], x: 2, y: 1, tip: 'Trận đấu. Nó đọc Intent và tự hiểu từng nút. Cùng seed (số khởi đầu cho phần ngẫu nhiên) và cùng dãy Intent thì ra cùng một trận.' },
        { id: 'mc', kind: 'class', role: 'Invoker (client)', name: 'MatchClient', file: MC, members: ['- _pending: Array[Intent]', '+ advance(intent)', '+ send_input: Callable'], x: 0, y: 3, tip: 'Chạy trên máy người chơi. Nó giữ các Intent mà server chưa trả lời, để đoán trước vị trí nhân vật.' },
        { id: 'srv', kind: 'class', role: 'Invoker (server)', name: 'ServerMatch', file: SM, members: ['+ seats (queue)', '+ input(peer_id, …)', '+ tick()'], x: 2, y: 3, tip: 'Chạy trên máy chủ. Mỗi ô của seats có một hàng đợi. Đến tick() lệnh mới được lấy ra để chạy.' },
      ],
      edges: [
        { from: 'vs', to: 'li', kind: 'assoc', label: '_local', tip: 'Màn hình giữ một LocalInput. Mỗi nhịp nó hỏi: người chơi đang bấm gì?' },
        { from: 'vs', to: 'ai', kind: 'depend', label: 'inputs', tip: 'Khi đấu với máy, màn hình tạo AIInput cho ghế còn lại.' },
        { from: 'vs', to: 'sim', kind: 'assoc', label: 'step()', tip: 'Chỉ có khi đấu với máy. Trong trận online, step() do server gọi.' },
        { from: 'li', to: 'it', kind: 'depend', label: 'tạo', tip: 'Mỗi nhịp tạo một Intent mới.' },
        { from: 'ai', to: 'it', kind: 'depend', label: 'trả về', tip: 'BasketballAI.decide() tạo Intent. AIInput chỉ chuyển nó ra ngoài.' },
        { from: 'sim', to: 'it', kind: 'depend', label: 'đọc', tip: 'Ở đây Receiver biết lệnh. Trong Command chuẩn thì ngược lại: lệnh biết Receiver.' },
        { from: 'mc', to: 'it', kind: 'aggregate', label: '_pending *', tip: 'Danh sách các Intent mà server chưa trả lời.' },
        { from: 'srv', to: 'it', kind: 'aggregate', label: 'queue *', tip: 'Mỗi ghế có một hàng Intent đang chờ đến lượt.' },
        { from: 'srv', to: 'sim', kind: 'compose', label: 'sim', tip: 'ServerMatch tạo và giữ MatchSim. Vậy là Invoker biết rõ Receiver. Command chuẩn không như thế.' },
        { from: 'mc', to: 'srv', kind: 'depend', label: 'qua mạng', tip: 'Client nén Intent bằng encode(), server dựng lại bằng decode(). Trên đường đi còn qua NetMatch và ServerMatches, không vẽ ở đây.' },
      ],
    },
    seq: {
      title: 'Một cú bấm phím trong trận online',
      actors: [{ id: 'v', name: 'VersusScreen' }, { id: 'l', name: 'LocalInput' }, { id: 'c', name: 'MatchClient' }, { id: 's', name: 'ServerMatch' }, { id: 'm', name: 'MatchSim' }],
      steps: [
        { from: 'v', to: 'l', msg: 'intent(sim)', text: 'Mỗi nhịp, màn hình hỏi LocalInput: người chơi đang bấm gì? LocalInput trả về một Intent.' },
        { from: 'v', to: 'c', msg: 'advance(intent)', text: 'Màn hình đưa Intent cho MatchClient, phần lo việc mạng ở máy người chơi. LocalInput không biết có MatchClient.' },
        { from: 'c', to: 'c', msg: 'gán seq, _pending.append()', text: 'MatchClient ghi số thứ tự lên Intent rồi cất vào _pending. Intent là đối tượng nên mới cất được.', code: { s: 'advance', a: 141, b: 144 } },
        { from: 'c', to: 's', msg: 'send_input → input()', text: 'Gửi lên server Intent mới, kèm hai cái ngay trước nó, phòng khi lần gửi trước bị lỡ. Vì vậy một Intent có thể tới server ba lần. Mỗi cái đã nén thành một số nguyên. Hai class ở giữa được lược đi.', code: { s: 'advance', a: 147, b: 155 } },
        { from: 's', to: 's', msg: 'decode(), bỏ trùng, queue', text: 'Server xem số thứ tự. Intent nào đã nhận rồi thì bỏ qua. Intent mới thì vào hàng đợi.', code: { s: 'input', a: 206, b: 213 } },
        { from: 's', to: 'm', msg: 'step(intents)', text: 'Đến nhịp của mình, server mới lấy lệnh ra và đưa cho trận đấu. Lệnh được tạo một lúc, được chạy một lúc khác.', code: { s: 'tick', a: 225, b: 228 } },
        { from: 'm', to: 'm', msg: '_start_action()', text: 'MatchSim đọc nút rồi tự quyết định làm gì. Trong Command chuẩn, việc này nằm ở execute() của lệnh.', code: { s: 'action', a: 620, b: 633 } },
        { from: 's', to: 'c', msg: 'snapshot (kèm last_seq)', text: 'Cứ 3 nhịp, server gửi về một snapshot, tức là bản chụp trận đấu. Client bỏ các lệnh server đã làm. Các lệnh còn chờ thì dùng để đoán tiếp vị trí nhân vật.', code: { s: 'replay', a: 182, b: 187 } },
      ],
    },
    walk: [
      { s: 'codec', text: 'Trước khi gửi, `Intent` được nén thành một con số. Con số gồm ba phần: hướng ngang, hướng dọc, các nút. Thứ đi qua mạng chỉ là **dữ liệu**, không có code nào đi theo.', notes: [{ line: 43, has: '<< 16', t: 'Mỗi phần chiếm 8 bit, ba phần là 24 bit. Phần cuối là các nút, mỗi nút một bit: 1 là đang giữ, 0 là không.' }] },
      { s: 'input', text: 'Đây là phần giống Command nhất: lệnh được **xếp hàng** để chạy sau. `seq` là số thứ tự của lệnh. Nhờ nó, một lệnh gửi ba lần vẫn chỉ vào hàng một lần.', notes: [{ line: 200, has: 'packed.size() > 8', t: 'Server không tin máy người chơi. Trận chưa chạy, người gửi không có ghế, hoặc gói có hơn 8 lệnh thì bỏ qua cả gói.' }, { line: 208, has: 'queued_seq', t: '`queued_seq` là số lớn nhất đã vào hàng. Lệnh có số nhỏ hơn hoặc bằng thì đã nhận rồi, bỏ qua.' }] },
      { s: 'action', text: 'Đây là phần **không** giống Command. Lệnh không tự làm gì. `MatchSim` đọc nút rồi dùng `if` để chọn việc. Cùng nút `THROW`, có bóng là ném, không có bóng là cướp.', notes: [{ line: 625, has: 'has_ball', t: '`elif` là `else if` trong Java. Đang cầm bóng và vừa bấm `THROW` thì ném.' }, { line: 627, has: 'not has_ball', t: 'Không cầm bóng, vừa bấm `THROW` hoặc `STEAL`, và đã hết thời gian chờ thì cướp bóng.' }] },
    ],
    benefits: [
      '`MatchSim` không cần biết ai đang điều khiển: người, máy hay mạng đều đưa vào `Intent`.',
      'Lệnh đánh số và xếp hàng được, nên bỏ được lệnh trùng và giữ đúng thứ tự.',
      'Client giữ lệnh chưa được xác nhận để dự đoán, nên phím phản hồi ngay dù mạng trễ.',
      'Cùng seed, cùng dãy `Intent` thì ra cùng một trận. Test `match_sim_test.gd` chạy lại một dãy và so từng byte.',
    ],
    without: 'Nếu bàn phím gọi thẳng `athlete.jump()`, mô phỏng sẽ dính vào bàn phím. Máy phải có đường điều khiển riêng, online lại thêm một đường nữa. Và vì lời gọi hàm không cất lại được, client không có gì để dự đoán lại khi trạng thái mới (snapshot) của server về.',
    withoutCode: `# Phác họa, KHÔNG có trong game
func _physics_process(_delta):
	if Input.is_action_pressed("jump"): athlete.jump()
	if Input.is_action_pressed("throw"): athlete.shoot()
	if computer_wants_jump(): other.jump()
	# online? thêm một bộ hàm nữa cho từng hành động
	# mất mạng một nhịp? cú bấm đã mất, không có gì để gửi lại`,
    limits: [
      'Không có interface Command, không có `execute()`, không có hoàn tác cho người chơi. `Intent` gần với một DTO.',
      'Thêm hành động mới phải sửa `MatchSim`, nên không có lợi ích Open/Closed của Command chuẩn.',
      '`ServerMatch` giữ thẳng `MatchSim`. Thứ được tách rời là **nguồn điều khiển** và mô phỏng, không phải Invoker và Receiver.',
      '`LocalInput`, `AIInput`, `TutorBot` không có class cha chung; gọi `intent()` theo duck typing (có hàm đúng tên là gọi được), nên sai kiểu chỉ lộ ra lúc chạy.',
      'Tài liệu thiết kế của game xếp các nguồn điều khiển vào **Strategy** (PD-045) và ghi Command là pattern hoãn lại, cho hiệu ứng hội thoại (PD-007).',
      'Tài liệu dự án không ghi lý do vì sao không có `execute()`. Các lý do trong bài (bảo mật, kích thước gói, nút tùy tình huống) là lập luận rút ra từ code.',
    ],
    drift: [
      { t: 'Code điều khiển và mạng (`input/`, `net/`) không đổi từ commit của báo cáo: đoạn báo cáo trích trong `input()` vẫn ở đúng dòng 206–213. `MatchSim` chỉ đổi công thức đường bay của bóng.', s: 'input' },
      { t: 'Hình 7.37 vẽ `LocalInput` gọi `advance()`. Ngay ở commit đó cũng không phải vậy: `VersusScreen` hỏi `intent()` rồi tự gọi `advance()`.' },
      { t: 'Hình 7.38 là trận với máy, nhưng hai Invoker trong Bảng 7.10 chỉ chạy khi online. Với máy, `VersusScreen` gọi thẳng `step()`, không có hàng đợi.', s: 'sources' },
      { t: 'Báo cáo chỉ kể `LocalInput` và `AIInput`. Còn `TutorBot` cho phần Học chơi, và ở server thì `ServerMatch` gọi `BasketballAI.decide()` trực tiếp, không qua `AIInput`.' },
      { t: 'Báo cáo nói “24 bit”: đúng là 24 bit có nghĩa, nhưng khi gửi, mỗi `Intent` nằm trong một phần tử 32 bit của `PackedInt32Array`.', s: 'codec' },
    ],
    recall: [
      ['Khi chơi bóng rổ qua mạng, tờ phiếu là gì, ai xếp hàng phiếu, ai đọc phiếu?', 'Tờ phiếu là `Intent`, ghi hướng chạy và các nút đang giữ. `ServerMatch` xếp hàng phiếu ở máy chủ, nên là Invoker. `MatchSim` đọc phiếu và thay đổi trận đấu, nên là Receiver.'],
      ['Vì sao chỉ nói là áp dụng Command một phần?', 'Vì `Intent` chỉ ghi dữ liệu. Nó không có `execute()` và không hoàn tác được. `MatchSim` phải tự đọc phiếu rồi quyết định làm gì.'],
    ],
    cite: [{ rp: '7.2.9', note: 'Command một phần trong đồ án' }, { rp: '7.3.3', note: 'đề xuất class cha cho nguồn điều khiển' }, { s: 'codec' }, { s: 'input' }, { s: 'action' }, { s: 'replay' }],
  },

  quiz: [
    { id: 'cmd-q1', stage: 1, level: 1, core: true, q: 'Dấu hiệu nào cho thấy nên nghĩ tới Command?', options: [
      { t: 'Có nhiều công thức tính cùng một kết quả và cần đổi qua lại lúc chạy', why: 'Đó là nhiều cách làm một việc, thuộc Strategy.' },
      { t: 'Cần chụp lại trạng thái của một đối tượng mà không lộ dữ liệu bên trong', why: 'Đó là Memento: lưu trạng thái, không phải lưu yêu cầu.' },
      { t: 'Cần cất yêu cầu lại để xếp hàng, chạy sau, gửi đi hoặc hoàn tác', ok: true, why: 'Đúng: yêu cầu phải thành đối tượng thì mới cất giữ được.' },
      { t: 'Cần một điểm vào đơn giản cho một nhóm class phức tạp phía sau', why: 'Đó là Facade.' } ] },
    { id: 'cmd-q11', stage: 1, level: 1, core: true, q: 'Ý chính của Command là gì?', options: [
      { t: 'Gọi hàm ngay khi bấm nút để chương trình phản hồi nhanh hơn', why: 'Gọi ngay là cách cũ: chạy xong là mất, không còn gì để hoàn tác.' },
      { t: 'Ghi mỗi yêu cầu thành một object để cất lại, chạy sau hoặc hoàn tác', ok: true, why: 'Đúng: giống tờ phiếu thay cho lời nói miệng.' },
      { t: 'Báo tin cho nhiều nơi cùng lúc mỗi khi một object thay đổi', why: 'Đó là Observer.' },
      { t: 'Đặt mỗi cách làm vào một class rồi đổi qua lại khi cần', why: 'Đó là Strategy. Command gói một việc cần làm, không phải một cách làm.' } ] },
    { id: 'cmd-q3', stage: 1, level: 2, core: true, q: 'Câu nào phân biệt đúng Command và Strategy?', options: [
      { t: 'Command giữ một object khác, còn Strategy dùng kế thừa', why: 'Cả hai đều giữ object khác và nhờ nó làm. Pattern dựa vào kế thừa là Template Method.' },
      { t: 'Command chỉ dùng cho giao diện, còn Strategy dùng cho thuật toán', why: 'Command còn dùng cho hàng đợi, nhật ký, giao dịch. Nút bấm chỉ là ví dụ quen.' },
      { t: 'Command luôn phải có `undo()`, còn Strategy thì không cần', why: '`undo()` chỉ thêm khi cần hoàn tác. Command tối thiểu chỉ cần `execute()`.' },
      { t: 'Command mô tả việc cần làm, Strategy mô tả cách làm một việc', ok: true, why: 'Đúng: “làm gì” so với “làm bằng cách nào”.' } ] },
    { id: 'cmd-q4', stage: 1, level: 2, q: 'Độ sáng tối đa là 100. Ảnh đang 95, lệnh “+10” chạy, rồi undo bằng cách “−10”. Kết quả?', options: [
      { t: 'Về đúng 95, vì hai phép tính ngược nhau', why: 'Chỉ đúng khi không chạm mức trần. Ở đây ảnh dừng ở 100.' },
      { t: 'Còn 90, vì lúc tăng đã bị chặn ở 100', ok: true, why: 'Đúng: thao tác ngược không đủ, lệnh phải nhớ giá trị cũ.' },
      { t: 'Vẫn 100, vì undo không chạy khi đã chạm trần', why: 'Không có quy tắc nào như vậy: 100 trừ 10 vẫn chạy bình thường.' },
      { t: 'Báo lỗi, vì undo cần có Memento', why: 'Memento là một cách lưu trạng thái, không bắt buộc. Lệnh tự nhớ một số cũng được.' } ] },
    { id: 'cmd-q5', stage: 2, level: 1, core: true, q: 'Trong trận bóng rổ, class nào đóng vai Receiver, tức là nơi việc thật xảy ra?', options: [
      { t: '`Intent`', why: 'Đây là bản thân lệnh, dạng chỉ có dữ liệu.' },
      { t: '`LocalInput`', why: 'Class này tạo lệnh từ bàn phím, không xử lý lệnh.' },
      { t: '`MatchSim`', ok: true, why: 'Đúng: nó đọc phiếu `Intent` rồi thay đổi trận đấu, giống bức ảnh trong câu chuyện.' },
      { t: '`ServerMatch`', why: 'Class này giữ hàng đợi và quyết định lúc chạy, tức là Invoker.' } ] },
    { id: 'cmd-q6', stage: 2, level: 2, s: 'input', q: '`queued_seq` đang là 11. Gói mới tới có `first_seq` = 10 và ba lệnh. Bao nhiêu lệnh được thêm vào hàng đợi?', options: [
      { t: 'Một, chỉ lệnh số 12', ok: true, why: 'Đúng: lệnh 10 và 11 có `seq <= queued_seq` nên bị bỏ qua.' },
      { t: 'Ba, vì server xếp mọi lệnh nhận được', why: 'Vậy lệnh 10 và 11 sẽ chạy hai lần. Dòng `continue` chặn việc này.' },
      { t: 'Không lệnh nào, vì gói bắt đầu từ lệnh cũ', why: 'Server xét từng lệnh, không bỏ cả gói vì phần đầu đã cũ.' },
      { t: 'Hai, lệnh số 11 và 12', why: 'Lệnh 11 bằng `queued_seq` nên cũng bị bỏ: điều kiện là `<=`.' } ] },
    { id: 'cmd-q7', stage: 2, level: 2, s: 'action', q: 'Cùng nút `THROW` có thể thành ném hoặc cướp bóng. Đoạn code cho thấy điều gì?', options: [
      { t: '`Intent` có hai lớp con, một cho ném và một cho cướp', why: 'Chỉ có một class `Intent`, không có lớp con.' },
      { t: '`LocalInput` đã chọn sẵn ném hay cướp trước khi gửi', why: '`LocalInput` chỉ báo nút đang giữ, không xét ai đang có bóng.' },
      { t: 'Đây là lỗi, hai hành động không được dùng chung một nút', why: 'Đây là chủ ý: J là nút hành động, tùy tình huống.' },
      { t: 'Bên nhận quyết định ý nghĩa của nút theo tình huống trận đấu', ok: true, why: 'Đúng: khác Command chuẩn, nơi lệnh tự biết mình làm gì.' } ] },
    { id: 'cmd-q8', stage: 2, level: 2, s: 'replay', q: 'Vì sao `MatchClient` bỏ các lệnh có `seq <= own.last_seq` khỏi `_pending`?', options: [
      { t: 'Vì các lệnh đó bị mất trên đường truyền', why: 'Ngược lại: `last_seq` cho biết server đã xử lý tới đâu.' },
      { t: 'Vì snapshot đã gồm kết quả của chúng, chạy nữa là tính hai lần', ok: true, why: 'Đúng: chỉ dự đoán tiếp các lệnh server chưa xử lý.' },
      { t: 'Vì người chơi đã hoàn tác các lệnh đó', why: 'Game không có hoàn tác thao tác trong trận.' },
      { t: 'Vì `_pending` chỉ được giữ tối đa ba lệnh', why: 'Ba là số lệnh gửi trong một gói. `_pending` giữ được tới 64 lệnh.' } ] },
    { id: 'cmd-q9', stage: 2, level: 2, core: true, q: 'Vì sao nhóm chỉ nói là áp dụng Command “một phần”?', options: [
      { t: 'Vì phiếu bị nén khi gửi nên mất thông tin so với bản gốc', why: 'Nén chỉ làm tròn hướng chạy. Đó không phải điều làm nên hay làm mất pattern.' },
      { t: 'Vì phiếu đi qua mạng, mà Command chỉ chạy trong một máy', why: 'Command vẫn hay dùng cho hàng đợi và gửi đi xa.' },
      { t: 'Vì phiếu chỉ ghi dữ liệu, không có `execute()` và không hoàn tác được', ok: true, why: 'Đúng: có phần “yêu cầu thành object”, thiếu phần tự làm. `MatchSim` phải đọc phiếu rồi tự quyết định.' },
      { t: 'Vì chỉ có bóng rổ dùng tới, các minigame khác thì không', why: '“Một phần” nói về cấu trúc của pattern còn thiếu gì, không nói về số minigame.' } ] },
    { id: 'cmd-q10', stage: 2, level: 3, s: 'sources', q: 'Ai đó bỏ vào `inputs` một đối tượng không có phương thức `intent()`. Chuyện gì xảy ra?', options: [
      { t: 'Chạy tới dòng `source.intent(sim)` mới báo lỗi', ok: true, why: 'Đúng: `source` kiểu `Variant` nên chỉ kiểm tra được lúc chạy. Có class cha chung thì phát hiện sớm hơn.' },
      { t: 'Lỗi ngay lúc biên dịch, vì `inputs` có kiểu rõ ràng', why: '`inputs` khai báo là `Array` không kèm kiểu phần tử.' },
      { t: 'Vận động viên đó đứng yên, vì `step()` tự bù `Intent` rỗng', why: '`step()` chỉ bù khi thiếu phần tử hoặc phần tử là null. Ở đây lỗi xảy ra trước đó.' },
      { t: 'Game tự thay bằng `AIInput`, vì ghế trống do máy chơi', why: 'Đoạn code không có xử lý này.' } ] },
  ],

  cards: [
    { id: 'cmd-c1', stage: 1, f: 'Command giải quyết bài toán gì?', b: 'Lời gọi hàm chạy xong là mất. Command biến yêu cầu thành một object. Nhờ vậy cất lại, xếp hàng, chạy sau, hoàn tác được.' },
    { id: 'cmd-c2', stage: 1, f: 'Ba vai trò chính của Command, và ai tạo lệnh?', b: '**Invoker** giữ lệnh và bảo lệnh chạy. **Command** ghi một việc cần làm. **Receiver** là nơi việc thật xảy ra. **Client** tạo lệnh.' },
    { id: 'cmd-c3', stage: 1, f: 'Command hay Strategy?', b: 'Command nói **làm việc gì**: một việc, cất lại được. Strategy nói **làm bằng cách nào**: nhiều cách cho cùng một việc.' },
    { id: 'cmd-c4', stage: 1, f: 'Command hay Memento khi hoàn tác?', b: 'Command lưu việc đã làm. Memento lưu trạng thái, tức là lúc đó trông thế nào. Hai cái hay dùng chung khi hoàn tác.' },
    { id: 'cmd-c10', stage: 1, f: 'Khi nào không cần Command?', b: 'Việc làm ngay, không cần cất lại, không cần hoàn tác. Khi đó gọi hàm trực tiếp dễ đọc hơn và ít class hơn.' },
    { id: 'cmd-c5', stage: 2, f: 'Command nằm ở đâu trong game?', b: 'Trong trận bóng rổ 1v1. Phiếu là `Intent`. Khi chơi qua mạng, `ServerMatch` xếp hàng phiếu (Invoker). `MatchSim` đọc phiếu và thay đổi trận đấu (Receiver).' },
    { id: 'cmd-c9', stage: 2, f: 'Vì sao thao tác trong bóng rổ được ghi thành phiếu?', b: 'Để đánh số, gửi qua mạng và xếp hàng được. Người chơi hay máy điều khiển thì trận đấu cũng đọc cùng một loại phiếu.' },
    { id: 'cmd-c6', stage: 2, f: 'Vì sao chỉ là “một phần”?', b: '`Intent` chỉ có dữ liệu: không có `execute()`, không hoàn tác. `MatchSim` đọc phiếu rồi tự quyết định làm gì.' },
  ],

  viva: [
    { id: 'cmd-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Command pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'obj', label: 'Đóng gói một yêu cầu thành đối tượng', w: 4, any: ['yêu cầu thành', 'yêu cầu + đối tượng', 'request + object', 'đóng gói + yêu cầu', 'đóng gói + lệnh', 'yêu cầu + object', 'thành đối tượng', 'thành một đối tượng', 'thành object', 'thành một object', 'lệnh + là một đối tượng', 'lệnh + là một object', 'lệnh + là đối tượng', 'lệnh + là object', 'lệnh + đối tượng riêng', 'vào một object', 'vào trong một object', 'vào một đối tượng', 'vào trong một đối tượng', 'vào object', 'biến + yêu cầu + object', 'mỗi yêu cầu là một', 'lời gọi + thành một', 'hành động + thành một', 'thao tác + thành một', 'đại diện cho một yêu cầu', 'đại diện cho một hành động', 'thành phiếu', 'thành một phiếu', 'thành tờ phiếu', 'thành một tờ phiếu', 'ra phiếu', 'vào phiếu', 'vào một phiếu', 'vào tờ phiếu', 'là một tờ phiếu', 'một tờ phiếu riêng', 'viết ra giấy', 'ghi ra giấy', 'thành tờ giấy', 'thành một tờ giấy', 'trong code là một object', 'đóng gói + việc'], hint: 'Command biến cái gì thành cái gì?' },
        { id: 'dec', label: 'Tách bên phát (Invoker) khỏi bên thực hiện (Receiver) qua execute()', w: 3, any: ['execute', 'không cần biết', 'chỉ bảo làm', 'chỉ nói làm đi', 'chỉ bảo lệnh', 'chỉ bảo phiếu', 'chỉ việc bảo', 'chỉ kêu làm', 'giữ phiếu + không biết', 'giữ chồng phiếu + không biết', 'giữ lệnh + không biết', 'không cần biết ai', 'không biết ai', 'tách + người gọi', 'tách + bên gọi', 'tách + bên gửi', 'tách + bên phát', 'bên gửi + bên nhận', 'người gửi + người nhận', 'không quan tâm ai', 'không quan tâm bên', 'invoker + không biết', 'invoker + không cần biết', 'không biết receiver', 'không phụ thuộc receiver', 'receiver + làm thật', 'receiver + thực hiện', 'receiver + xử lý', 'tách + nơi gọi', 'giảm phụ thuộc', 'giảm coupling', 'loose coupling', 'nơi gọi + nơi làm', 'bên gọi + bên làm', 'nút bấm + không biết', 'tách rời', 'không dính'], hint: 'Bên phát lệnh và bên làm việc thật tên gì, nối nhau bằng phương thức nào?' },
        { id: 'use', label: 'Nhờ đó xếp hàng, lưu, chạy sau hoặc hoàn tác được', w: 3, any: ['xếp hàng', 'hàng đợi', 'queue', 'hoàn tác', 'undo', 'chạy sau', 'thực hiện sau', 'chạy lại', 'nhật ký', 'log', 'lưu lại', 'trì hoãn', 'lịch sử', 'cất đi', 'gọi sau', 'để sau', 'quay lại bước trước', 'lưu trữ', 'lưu + chạy sau', 'ctrl z', 'quay lại', 'làm lại', 'redo', 'macro', 'gửi qua mạng', 'lên lịch', 'để dành', 'cất lại', 'cất được', 'trả lại', 'làm sau', 'lát làm', 'lát nữa', 'làm ngược lại', 'bỏ được việc vừa làm', 'giữ lại được'], hint: 'Có đối tượng lệnh rồi thì làm thêm được gì?' },
      ],
      wrong: [
        { any: ['invoker giữ receiver', 'invoker giữ tham chiếu tới receiver', 'giữ một tham chiếu tới receiver và gọi', 'và gọi thẳng receiver', 'và gọi thẳng phương thức của receiver', 'invoker sẽ gọi thẳng receiver', 'invoker sẽ gọi trực tiếp receiver', 'invoker sẽ giữ receiver', 'invoker phải biết receiver'], fix: 'Trong Command chuẩn, Invoker chỉ gọi `execute()`. **Lệnh** mới là bên giữ Receiver.' },
        { any: ['bắt buộc phải có undo', 'luôn phải có undo', 'phải có undo mới là'], fix: '`undo()` là phần mở rộng. Tối thiểu chỉ cần `execute()`.' },
      ],
      model: 'Bình thường gọi hàm thì chạy xong là mất. Command biến mỗi yêu cầu thành một object, gọi là lệnh. Nhờ vậy lệnh cất lại được, xếp hàng, chạy sau hoặc hoàn tác được. Nơi giữ lệnh gọi là Invoker. Nó chỉ gọi execute, không cần biết lệnh làm gì. Lệnh nhờ Receiver làm việc thật. Người tạo lệnh gọi là Client. Ví dụ app chỉnh ảnh: mỗi lần tăng sáng là một lệnh có nhớ độ sáng cũ, bấm hoàn tác thì lấy lệnh cuối ra trả lại.',
      memo: 'Biến lời nói thành tờ phiếu: cất được, chuyển được, rút lại được.',
      follow: [
        { miss: 'dec', q: 'Khi Invoker gọi `execute()`, làm sao việc đến đúng Receiver?', points: [
          { id: 'hold', label: 'Lệnh giữ sẵn tham chiếu tới Receiver', w: 6, any: ['lệnh giữ', 'command giữ', 'giữ tham chiếu', 'gắn sẵn', 'gắn receiver', 'chứa receiver', 'giữ receiver', 'constructor', 'hàm tạo', 'truyền vào khi tạo', 'có sẵn receiver', 'phiếu ghi sẵn', 'phiếu ghi chỉnh ảnh nào', 'trên phiếu có ghi', 'trong phiếu có ghi', 'ghi ảnh nào', 'phiếu giữ', 'phiếu biết', 'lệnh biết', 'truyền receiver', 'đưa receiver', 'đưa object receiver', 'lưu receiver', 'cầm receiver', 'tham chiếu tới receiver', 'receiver + lúc tạo', 'receiver + khi tạo', 'client + gắn', 'lúc khởi tạo', 'command + receiver bên trong', 'field + receiver', 'biến + receiver', 'đã được gắn'], hint: 'Trong đối tượng lệnh có gì?' },
          { id: 'call', label: 'execute() gọi phương thức của Receiver', w: 4, any: ['execute gọi', 'gọi phương thức', 'gọi hàm', 'receiver.', 'ủy quyền', 'gọi receiver', 'gọi tới', 'gọi sang', 'gọi method', 'gọi đúng method', 'gọi đúng hàm', 'chuyển cho receiver', 'gọi vào receiver', 'nhờ receiver', 'nhờ bức ảnh', 'nhờ ảnh', 'phiếu tự nhờ'], hint: 'Bên trong `execute()` viết gì?' } ],
          model: 'Lệnh giữ sẵn tham chiếu tới Receiver, được gắn khi Client tạo lệnh. Bên trong, execute gọi phương thức tương ứng của Receiver.' },
        { q: 'Muốn hoàn tác nhiều bước liên tiếp thì Invoker cần gì?', points: [
          { id: 'stack', label: 'Giữ một ngăn xếp các lệnh đã chạy', w: 6, any: ['ngăn xếp', 'stack', 'lịch sử', 'danh sách lệnh', 'history', 'danh sách các lệnh', 'danh sách + lệnh', 'list + lệnh', 'mảng + lệnh', 'nhớ các lệnh', 'lưu các lệnh', 'nhớ những lệnh', 'lưu lại các lệnh', 'mảng các', 'chồng lệnh', 'chồng phiếu', 'xếp chồng', 'giữ các phiếu', 'giữ hết phiếu', 'cất hết phiếu'], hint: 'Nhớ một lệnh cuối có đủ không?' },
          { id: 'pop', label: 'Lấy lệnh gần nhất ra và gọi undo()', w: 4, any: ['gọi undo', 'undo của', 'pop', 'gần nhất', 'lấy ra', 'ngược lại', 'lệnh cuối', 'lệnh mới nhất', 'trên cùng', 'cuối cùng + undo', 'lấy ra + undo', 'gần đây nhất', 'mới nhất', 'trên đỉnh', 'lùi từng', 'từ cuối', 'undo từng', 'ngược từ'], hint: 'Mỗi lần bấm Hoàn tác thì làm gì với ngăn xếp?' } ],
          model: 'Invoker giữ một ngăn xếp các lệnh đã chạy. Mỗi lần hoàn tác, nó lấy lệnh gần nhất ra và gọi undo của lệnh đó.' },
      ] },
    { id: 'cmd-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Command cho thao tác của người chơi trong trận bóng rổ? Nếu không dùng thì sao?',
      points: [
        { id: 'keep', label: 'Chơi qua mạng nên thao tác phải cất lại, đánh số, gửi đi, xếp hàng được', w: 4, any: ['cất lại', 'cất được', 'cất giữ', 'giữ lại được', 'lưu lại', 'đánh số', 'số thứ tự', 'xếp hàng', 'hàng đợi', 'queue', 'gửi đi', 'gửi qua mạng', 'gửi lên server', 'gửi lên máy chủ', 'gửi cho server', 'gửi + server', 'gửi + máy chủ', 'chơi qua mạng', 'chơi online', 'chơi mạng', 'chạy sau', 'chờ tới lượt', 'chờ đến lượt', 'gửi được', 'xếp thứ tự'], hint: 'Chơi qua mạng thì thao tác phải đi đâu trước khi được thực hiện?' },
        { id: 'bad', label: 'Không dùng: gọi thẳng hàm thì chạy xong là mất', w: 3, any: ['gọi thẳng', 'gọi trực tiếp', 'gọi hàm trực tiếp', 'gọi luôn hàm', 'gọi hàm luôn', 'là mất', 'mất luôn', 'bị mất', 'mất dấu', 'biến mất', 'không còn gì', 'không lưu được', 'không cất được', 'không giữ lại được', 'không gửi được', 'không xếp hàng được', 'không có gì để', 'dính vào bàn phím', 'dính với bàn phím', 'phụ thuộc bàn phím', 'phụ thuộc vào bàn phím', 'đường riêng', 'đường điều khiển riêng', 'viết riêng', 'mất tiêu', 'là hết', 'chẳng có gì để', 'chẳng còn gì', 'dính luôn vào'], hint: 'Thử cho phím bấm gọi thẳng hàm nhảy. Hàm chạy xong thì còn lại gì?' },
        { id: 'same', label: 'Người chơi hay máy điều khiển đều viết ra cùng một loại phiếu', w: 3, any: ['cùng một loại', 'cùng loại phiếu', 'cùng một kiểu', 'cùng kiểu', 'máy điều khiển', 'máy hay người', 'người hay máy', 'người hoặc máy', 'người và máy', 'người chơi hay máy', 'người chơi và máy', 'người chơi hoặc máy', 'ai điều khiển', 'ai đang điều khiển', 'đối thủ máy', 'đối thủ là máy', 'máy chơi', 'aiinput', 'bot', 'ai cũng', 'chỉ đọc intent', 'chỉ đọc phiếu', 'chỉ cần đọc', 'đều tạo ra intent', 'đều ra intent', 'đều là intent', 'đều thành intent', 'đối thủ do máy', 'cũng viết phiếu', 'cùng kiểu tin'], hint: 'Đối thủ có khi do máy điều khiển. Trận đấu có phải phân biệt không?' },
      ],
      wrong: [{ any: ['để người chơi hoàn tác', 'để hoàn tác thao tác', 'để có thể hoàn tác', 'để làm chức năng hoàn tác', 'để undo'], fix: 'Trận bóng rổ không có hoàn tác. Lý do ở đây là thao tác cần được đánh số, gửi đi và xếp hàng.' }],
      model: 'Trận bóng rổ chơi qua mạng nên thao tác của người chơi phải đánh số, gửi đi và xếp hàng được. Nếu phím bấm gọi thẳng hàm nhảy thì hàm chạy xong là mất, không còn gì để gửi. Vì vậy mỗi nhịp, thao tác được ghi thành một object tên là Intent. Người chơi hay máy điều khiển đều viết ra cùng một loại phiếu, trận đấu chỉ việc đọc phiếu. Game mới dùng một phần Command, vì Intent không có execute và không hoàn tác được.',
      memo: 'Có phiếu mới gửi đi và xếp hàng được.',
      follow: [
        { miss: 'bad', q: 'Vậy cho phím bấm gọi thẳng hàm nhảy thì có gì không ổn?', points: [
          { id: 'lost', label: 'Hàm chạy xong là mất, không còn gì để gửi hay xếp hàng', w: 10, any: ['là mất', 'mất luôn', 'bị mất', 'biến mất', 'không còn gì', 'không lưu', 'không cất', 'không giữ', 'không gửi', 'không xếp hàng', 'không đánh số', 'không có gì để', 'đường riêng', 'dính vào', 'phụ thuộc bàn phím', 'phụ thuộc vào bàn phím', 'không dùng lại'], hint: 'Gọi hàm xong rồi thì lấy gì để gửi cho máy chủ?' } ],
          model: 'Hàm chạy xong là mất, không còn gì để đánh số, gửi cho máy chủ hay xếp hàng. Đối thủ do máy điều khiển cũng phải có một đường riêng.' },
        { q: 'Dùng Command ở đây có điểm gì chưa trọn vẹn?', points: [
          { id: 'lim', label: 'Phiếu chỉ có dữ liệu, không execute(), không hoàn tác; thêm hành động vẫn sửa MatchSim', w: 10, any: ['một phần', 'không có execute', 'thiếu execute', 'không execute', 'chưa có execute', 'chỉ có dữ liệu', 'chỉ ghi dữ liệu', 'chỉ chở dữ liệu', 'chỉ chứa dữ liệu', 'chỉ là dữ liệu', 'dto', 'không hoàn tác', 'không có hoàn tác', 'không có undo', 'không undo', 'sửa matchsim', 'vẫn phải sửa', 'không tự làm', 'không tự chạy'], hint: 'So với tờ phiếu trong chuyện, phiếu của game thiếu phần nào?' } ],
          model: 'Game mới áp dụng một phần. Intent chỉ có dữ liệu, không có execute và không hoàn tác được. Muốn thêm hành động mới thì vẫn phải sửa MatchSim.' },
      ] },
    { id: 'cmd-v2', level: 'co-ban', kind: 'khac', q: 'Command khác Strategy ở chỗ nào? Cả hai đều đặt một thứ vào class riêng rồi đưa cho nơi khác gọi.',
      points: [
        { id: 'cmd', label: 'Command: một việc cần làm (làm gì)', w: 4, any: ['cất việc', 'làm gì', 'làm việc gì', 'việc cần làm', 'một yêu cầu', 'gói một việc', 'là một việc', 'một hành động', 'một thao tác', 'hành động cần', 'command lưu thao tác', 'command lưu việc', 'command lưu hành động', 'command nhớ', 'gói hành động', 'gói yêu cầu', 'gói thao tác', 'gói lại thao tác', 'đóng gói một', 'đóng gói yêu cầu', 'đóng gói hành động', 'đóng gói thao tác', 'thực hiện cái gì', 'làm cái gì', 'cần làm', 'việc phải làm', 'đại diện cho hành động', 'command là hành động', 'command là yêu cầu', 'command là lệnh', 'việc mình muốn làm', 'tờ phiếu', 'việc cụ thể'], hint: 'Đối tượng Command mô tả điều gì?' },
        { id: 'str', label: 'Strategy: một cách làm, thay nhau cho cùng một việc', w: 4, any: ['cách làm', 'bằng cách nào', 'làm thế nào', 'như thế nào', 'thuật toán', 'nhiều cách', 'cách thực hiện', 'cách giải', 'cách tính', 'algorithm', 'làm sao', 'làm kiểu nào', 'chọn một cách', 'các cách khác nhau', 'cách khác nhau', 'mấy cách', 'các cách', 'đổi cách', 'cách nào'], hint: 'Các strategy khác nhau ở điểm gì?' },
        { id: 'store', label: 'Việc đó cất lại được để chạy sau hoặc hoàn tác', w: 2, any: ['cất lại', 'cất được', 'cất đi', 'cất giữ', 'lưu lại', 'giữ lại', 'xếp hàng', 'hàng đợi', 'chạy sau', 'làm sau', 'để sau', 'gửi đi', 'hoàn tác', 'undo', 'trả lại', 'quay lại', 'lịch sử'], hint: 'Làm xong rồi, tờ phiếu còn dùng để làm gì?' },
      ],
      swap: 'Bạn đang nói ngược. Command nói **làm việc gì** và cất lại được. Strategy nói **làm bằng cách nào**, có nhiều cách thay nhau cho cùng một việc.',
      sides: [
        { name: ['command'], says: ['cất việc', 'làm gì', 'làm việc gì', 'làm cái gì', 'việc cần làm', 'việc mình muốn làm', 'việc đã làm', 'một yêu cầu', 'mỗi yêu cầu', 'gói yêu cầu', 'gói một việc', 'cất lại', 'cất đi', 'cất được', 'giữ lại được', 'xếp hàng', 'hàng đợi', 'hoàn tác', 'undo', 'trả lại', 'làm sau', 'chạy sau', 'để sau', 'gửi đi', 'phiếu', 'tăng sáng', 'chỉnh ảnh'] },
        { name: ['strategy', 'chiến lược'], says: ['cách làm', 'cách nào', 'kiểu nào', 'làm thế nào', 'như thế nào', 'làm sao', 'nhiều cách', 'mấy cách', 'các cách', 'chọn một cách', 'chọn cách', 'đổi cách', 'cách khác', 'cách tính', 'cách thực hiện', 'thay nhau', 'thay thế nhau', 'thuật toán', 'công thức', 'đi học', 'tới trường', 'xe buýt', 'xe máy'] },
      ],
      wrong: [{ any: ['memento lưu thao tác', 'memento lưu lệnh', 'memento lưu hành động', 'memento lưu các thao tác', 'memento lưu lại thao tác', 'memento lưu lại các thao tác', 'memento thì lưu thao tác', 'memento giữ thao tác'], fix: 'Ngược rồi: Memento lưu **trạng thái**. Command gói **thao tác**; nó có thể nhớ thêm giá trị cũ để hoàn tác, nhưng đó chỉ là phần phụ.' }],
      model: 'Command gói một việc cần làm, tức là trả lời câu hỏi làm gì, ví dụ tăng sáng tấm ảnh này thêm 10. Việc đó cất lại được để xếp hàng, chạy sau hoặc hoàn tác. Strategy gói một cách làm. Có nhiều cách cho cùng một việc và ta chọn một cách, ví dụ đi học bằng xe buýt hay xe máy. Nhìn code thì giống nhau, vì cả hai đều có class riêng theo chung một interface. Khi phân vân, em hỏi: object đó nói làm việc gì, hay làm bằng cách nào?',
      memo: 'Command: làm việc gì. Strategy: làm bằng cách nào.',
      follow: [
        { q: 'Memento cũng dùng khi hoàn tác. Vậy Command khác Memento ở chỗ nào?', points: [
          { id: 'act', label: 'Command lưu việc đã làm', w: 5, any: ['việc đã làm', 'đã làm gì', 'làm gì', 'việc cần làm', 'thao tác', 'hành động', 'yêu cầu', 'lưu việc', 'ghi việc', 'nhớ việc', 'một việc'], hint: 'Tờ phiếu ghi lại điều gì?' },
          { id: 'mem', label: 'Memento lưu trạng thái lúc đó', w: 5, any: ['trạng thái', 'state', 'snapshot', 'ảnh chụp', 'bản chụp', 'bản lưu', 'chụp lại', 'tình trạng', 'lúc đó trông', 'lúc đó ra sao'], hint: 'Memento cất giữ điều gì?' } ],
          model: 'Command lưu việc đã làm, ví dụ tăng sáng thêm 10. Memento lưu trạng thái, tức là lúc đó tấm ảnh trông thế nào. Hai pattern hay đi cùng nhau: lệnh nhờ Memento giữ trạng thái cũ để hoàn tác.',
          wrong: [
            { any: ['command lưu trạng thái', 'command lưu lại trạng thái', 'command thì lưu trạng thái', 'command lưu tình trạng', 'command cất trạng thái', 'command cất tình trạng', 'command nhớ trạng thái', 'command nhớ tình trạng', 'command giữ trạng thái', 'command chụp', 'command thì chụp', 'command là trạng thái', 'command là bản chụp'], fix: 'Ngược rồi: Command lưu **việc đã làm**.' },
            { any: ['memento lưu thao tác', 'memento lưu các thao tác', 'memento lưu lại thao tác', 'memento lưu lại các thao tác', 'memento thì lưu thao tác', 'memento thì lưu các thao tác', 'memento lưu việc', 'memento thì lưu việc', 'memento lưu lại việc', 'memento nhớ việc', 'memento thì nhớ việc', 'memento cất việc', 'memento ghi việc', 'memento ghi lại việc', 'memento lưu hành động', 'memento là việc đã làm', 'memento là thao tác'], fix: 'Ngược rồi: Memento lưu **trạng thái lúc đó**.' },
          ] },
      ] },
    { id: 'cmd-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Command ở đâu? Chỉ rõ từng vai trò và cho biết áp dụng đến mức nào.',
      points: [
        { id: 'int', label: 'Lệnh là Intent, trong trận bóng rổ', w: 3, any: ['intent'], hint: 'Class nào gói thao tác của một nhịp?' },
        { id: 'inv', label: 'Invoker: ServerMatch / MatchClient', w: 2, any: ['servermatch', 'server match', 'server_match', 'matchclient', 'match client', 'versusscreen'], hint: 'Class nào giữ hàng đợi và quyết định lúc chạy?' },
        { id: 'rec', label: 'Receiver: MatchSim', w: 2, any: ['matchsim', 'match sim', 'match_sim'], hint: 'Class nào đọc lệnh và thay đổi trận đấu?' },
        { id: 'part', label: 'Chỉ một phần: không có execute(), không undo', w: 3, any: ['một phần', 'không có execute', 'thiếu execute', 'không execute', 'chỉ chứa dữ liệu', 'chỉ là dữ liệu', 'chỉ có dữ liệu', 'chưa đầy đủ', 'không đầy đủ', 'thiếu interface', 'không có interface', 'không có undo', 'không có hàm execute', 'chỉ mang dữ liệu', 'không tự thực thi', 'không tự chạy', 'chưa đủ chuẩn', 'chưa chuẩn', 'không có hoàn tác', 'không có chức năng hoàn tác', 'chưa có execute', 'không giữ receiver', 'không biết receiver', 'không tự biết', 'không trọn vẹn', 'chẳng undo', 'chưa trọn vẹn', 'không hoàn chỉnh', 'chưa hoàn chỉnh', 'execute + chưa có', 'không undo', 'chưa có undo', 'thiếu undo', 'biến thể', 'chưa đủ command', 'không hoàn tác', 'không tự làm', 'chỉ ghi dữ liệu', 'chỉ chở dữ liệu'], hint: 'So với cấu trúc chuẩn còn thiếu gì?' },
      ],
      wrong: [
        { any: ['intent có execute', 'em áp dụng đầy đủ', 'em đã áp dụng đầy đủ', 'game áp dụng đầy đủ', 'đã áp dụng đầy đủ', 'có áp dụng đầy đủ', 'intent có hàm execute', 'intent có sẵn execute', 'em gọi intent.execute', 'game gọi intent.execute', 'server gọi intent.execute', 'rồi gọi intent.execute', 'sẽ gọi intent.execute'], fix: '`Intent` không có `execute()`. Báo cáo ghi rõ đây chỉ là áp dụng một phần.' },
        { any: ['receiver là intent', 'intent là receiver', 'matchsim là invoker', 'invoker là matchsim'], fix: '`Intent` là lệnh, `MatchSim` là Receiver, `ServerMatch` và `MatchClient` là Invoker.' },
      ],
      model: 'Nhóm em áp dụng một phần Command ở trận bóng rổ 1v1. Lệnh là Intent, gồm hướng chạy và các nút đang giữ trong một nhịp. LocalInput tạo lệnh từ bàn phím, AIInput tạo lệnh cho máy. Invoker là MatchClient và ServerMatch: chúng đánh số, xếp hàng và quyết định khi nào chạy. Receiver là MatchSim. Gọi là một phần vì Intent chỉ chứa dữ liệu, không có execute. MatchSim đọc phiếu rồi tự quyết định làm gì, và trận đấu không có hoàn tác.',
      memo: 'Intent là phiếu, ServerMatch xếp phiếu, MatchSim đọc phiếu.',
      follow: [
        { miss: 'part', q: 'Em gọi `intent.execute()` ở đâu?', points: [
          { id: 'no', label: 'Không có, Intent chỉ có dữ liệu', w: 5, any: ['không có', 'không gọi', 'không tồn tại', 'chỉ có dữ liệu', 'chỉ chứa dữ liệu', 'chỉ là dữ liệu', 'làm gì có', 'đâu có', 'chỉ là data', 'chỉ mang', 'chẳng có', 'không hề có', 'chỉ giữ dữ liệu', 'chỉ chứa', 'không ở đâu', 'chưa có'], hint: 'Class `Intent` có những phương thức nào?' },
          { id: 'who', label: 'MatchSim.step() tự đọc và xử lý', w: 5, any: ['matchsim', 'match sim', 'step', 'bên nhận', 'receiver', '_start_action', 'bên trong trận', 'trận tự đọc'], hint: 'Vậy ai biến nút bấm thành hành động?' } ],
          model: 'Không có chỗ nào ạ. Intent chỉ chứa dữ liệu. MatchSim trong step đọc các nút rồi tự quyết định hành động, nên nhóm em chỉ nhận là áp dụng một phần.' },
        { q: 'Trận với máy không qua mạng. Khi đó phiếu có phải xếp hàng không? Nơi nào đưa phiếu cho trận đấu?', points: [
          { id: 'vs', label: 'Màn hình trận đấu (VersusScreen) đưa thẳng phiếu cho MatchSim', w: 3, any: ['versusscreen', 'versus screen', 'versus_screen', 'màn hình trận', 'màn hình chơi', '_physics_process'], hint: 'Không có máy chủ thì phần nào trên máy bạn làm việc này?' },
          { id: 'noq', label: 'Không có hàng đợi, đọc ngay', w: 7, any: ['đọc ngay', 'đọc luôn', 'không phải xếp hàng', 'không cần xếp hàng', 'khỏi xếp hàng', 'không có hàng đợi', 'không xếp hàng', 'chạy ngay', 'gọi thẳng', 'gọi trực tiếp', 'gọi ngay', 'không cần hàng đợi', 'không qua hàng đợi', 'không cần queue', 'không có queue', 'không qua queue', 'chạy luôn', 'chạy liền', 'gọi luôn', 'đưa thẳng', 'không phải chờ', 'chẳng phải chờ', 'khỏi chờ', 'tức thì', 'xử lý ngay', 'gọi step ngay', 'dùng ngay', 'trong cùng nhịp', 'ngay trong nhịp'], hint: 'Lệnh có phải chờ không?' } ],
          model: 'Không phải xếp hàng, phiếu được đọc ngay trong nhịp đó. Nơi đưa phiếu là màn hình trận đấu, class VersusScreen, nên lúc này nó là Invoker. Mỗi nhịp nó lấy Intent của hai bên rồi đưa thẳng cho MatchSim. Bảng trong báo cáo chỉ liệt kê hai Invoker của trận online.' },
      ] },
    { id: 'cmd-v4', level: 'ung-dung', s: 'input', q: 'Nhìn vào `ServerMatch.input()`: giải thích từng bước, và cho biết vì sao một lệnh gửi ba lần không bị chạy ba lần.',
      points: [
        { id: 'chk', label: 'Kiểm tra trước: đang đấu, có ghế, gói không quá lớn', w: 2, any: ['kiểm tra', 'packed.size', 'quá 8', 'có ghế', 'đang chơi', 'phase', 'seat', 'hợp lệ', 'không tin client', 'quá nhiều lệnh', 'xem trận', 'điều kiện', 'người gửi', 'từ chối', 'quá dài', 'quá lớn', 'bị chặn', 'chặn lại', 'chặn trước'], hint: 'Ba dòng đầu từ chối những trường hợp nào?' },
        { id: 'dup', label: 'Bỏ lệnh trùng nhờ số thứ tự seq so với queued_seq', w: 5, any: ['queued_seq', 'số thứ tự', 'seq', 'đánh số', 'bỏ trùng', 'bỏ lệnh trùng', 'sequence', 'số + đã nhận', 'trùng thì bỏ', 'trùng là bỏ', 'trùng + bỏ qua', 'số lớn nhất', 'lệnh cũ + bỏ', 'đã có + bỏ qua', 'đã nhận rồi', 'đánh dấu', 'đã vào hàng'], hint: 'Mỗi lệnh có gì để nhận ra nó đã tới rồi?' },
        { id: 'q', label: 'Giải mã rồi thêm vào hàng đợi, tick() mới chạy', w: 3, any: ['hàng đợi', 'queue', 'xếp hàng', 'append', 'chờ tick', 'đợi tick', 'đến tick', 'tới tick', 'tick mới', 'lấy ra ở tick'], hint: 'Lệnh còn lại đi đâu? Có chạy ngay không?' },
      ],
      wrong: [{ any: ['input gọi step', 'input chạy lệnh ngay', 'chạy ngay khi nhận', 'thực thi ngay khi nhận', 'chạy lệnh ngay', 'chạy luôn lệnh', 'chạy lệnh đó ngay', 'thực hiện lệnh ngay', 'xử lý lệnh ngay'], fix: '`input()` chỉ xếp hàng. Lệnh chạy ở `tick()`, mỗi nhịp một lệnh cho mỗi ghế.' }],
      model: 'Đầu tiên server kiểm tra: trận đang chơi, người gửi có ghế, gói không quá tám lệnh. Rồi với từng số nguyên trong gói, nó tính số thứ tự seq. Nếu seq nhỏ hơn hoặc bằng queued_seq thì lệnh đã vào hàng rồi nên bỏ qua; nhờ vậy gửi lặp ba lần vẫn chỉ vào hàng một lần. Lệnh mới được decode thành Intent và thêm vào hàng đợi. Hàm này không chạy lệnh; đến tick server mới lấy ra và gọi step. Nếu hàng trống, server tạm giữ lệnh cuối tối đa mười hai nhịp, vì Intent ghi nút đang giữ chứ không ghi cú bấm.',
      memo: 'Kiểm tra, bỏ trùng, xếp hàng; chạy là việc của tick().',
      follow: [
        { miss: 'dup', q: 'Vì sao client lại gửi mỗi lệnh ba lần?', points: [
          { id: 'loss', label: 'Dự phòng: mất một gói thì gói sau vẫn mang lệnh đó', w: 7, any: ['mất gói', 'mất tin', 'dự phòng', 'gói bị mất', 'bị rớt', 'rớt gói', 'thất lạc', 'mất mạng', 'mất một gói', 'gói không tới', 'bị rơi', 'làm rơi', 'rơi mất', 'gói bị rơi', 'gói + bị mất', 'rớt một gói', 'mất vài gói', 'mất 1 gói', 'rớt mạng', 'mất đi', 'mất dữ liệu', 'mất lệnh', 'lệnh bị mất', 'rớt mất', 'phòng khi', 'phòng trường hợp', 'bù lại', 'bù cho', 'mạng chập chờn', 'không đến nơi', 'packet loss'], hint: 'Nếu một gói không tới nơi thì sao?' },
          { id: 'num', label: 'REDUNDANCY = 3: lệnh mới kèm hai lệnh trước', w: 3, any: ['redundancy', 'hai lệnh trước', 'hai cái trước', '2 lệnh trước', 'lệnh liền trước', 'lệnh trước đó', 'gói sau', 'gói kế', 'hai lệnh ngay trước', 'hai lệnh cũ', 'gói tiếp theo', 'lệnh cũ', 'mấy lệnh trước', 'vài lệnh trước', 'các lệnh trước', 'hai lệnh liền', 'hai lệnh gần', 'gói tiếp', 'lần gửi sau', 'kèm lệnh', 'kèm theo hai', 'gửi kèm'], hint: 'Mỗi gói gồm những lệnh nào?' } ],
          model: 'Để dự phòng. Mỗi gói mang lệnh mới và hai lệnh trước, nên mất một gói thì gói sau vẫn có đủ. Server dựa vào số thứ tự để bỏ phần trùng.' },
        { q: 'Game chạy qua WebSocket, tức là trên TCP, vốn đã tự gửi lại. Vậy gửi ba lần có thừa không?', points: [
          { id: 'admit', label: 'Đúng là khi còn kết nối, TCP không để mất gói', w: 5, any: ['đúng là', 'tcp tự', 'tcp đã', 'tcp gửi lại', 'không mất gói', 'ít tác dụng', 'gần như thừa', 'có phần thừa', 'hơi thừa', 'thầy nói đúng', 'tcp bảo đảm', 'tcp đảm bảo', 'dạ có thừa', 'thừa thật', 'tcp không để mất', 'tcp không làm mất', 'tcp + gửi lại', 'tcp lo', 'không bị mất', 'công nhận', 'gần như dư', 'hơi dư', 'không có nhiều tác dụng', 'không nhiều tác dụng', 'em đồng ý', 'không cần thiết lắm', 'tcp lo rồi', 'dư thừa', 'hơi lãng phí', 'hầu như không cần', 'thầy đúng', 'tcp có gửi lại', 'không mất'], hint: 'Nên thừa nhận điều gì trước?' },
          { id: 'why', label: 'Vẫn giữ vì rẻ và lõi mạng không phụ thuộc loại kết nối (test với link mất gói)', w: 5, any: ['rẻ', 'chi phí nhỏ', 'rất nhỏ', 'nhỏ gọn', 'vài byte', 'ít tốn', 'không tốn', 'không phụ thuộc', 'đổi giao thức', 'unreliable', 'test', 'kiểm thử', 'mô phỏng', 'sang udp', 'không đáng kể', 'chẳng đáng', 'đổi đường truyền', 'loại kết nối', 'loại đường truyền', 'đường truyền giả', 'rất nhẹ', 'khá nhẹ', 'nhẹ hều', 'không tốn kém', 'chi phí thấp', 'tốn ít', 'ít byte', 'chẳng tốn', 'đổi sang', 'giả lập', 'loại mạng', 'sau này đổi', 'không biết + đường truyền'], hint: 'Chi phí là bao nhiêu, và `MatchClient` có biết mình chạy trên WebSocket không?' } ],
          model: 'Thầy nói đúng, khi còn kết nối thì TCP tự gửi lại nên phần này ít tác dụng. Nhưng nó rẻ, mỗi lệnh chỉ thêm vài byte, và MatchClient không phụ thuộc loại kết nối: bộ test chạy nó trên một đường truyền mô phỏng mất mười phần trăm gói.' },
      ] },
    { id: 'cmd-v5', level: 'tinh-huong', q: 'Có bạn đề nghị: cho `Intent` thêm `execute()`, client gửi nguyên đối tượng lệnh lên và server chỉ việc gọi. Em đồng ý không?',
      points: [
        { id: 'sec', label: 'Bảo mật: server không được chạy hành vi do client gửi', w: 4, any: ['bảo mật', 'an toàn', 'gian lận', 'hack', 'cheat', 'không tin client', 'không tin tưởng', 'mã độc', 'code của client', 'client gửi code', 'tấn công', 'độc hại', 'không thể tin', 'không được tin', 'người chơi sửa', 'sửa hàm', 'sửa + execute', 'code do client', 'ăn gian', 'sửa client', 'chỉnh sửa client', 'cho mình + điểm', 'tự viết execute', 'viết hàm execute', 'nơi nắm luật', 'server phải kiểm tra', 'server tự kiểm tra', 'nguy hiểm', 'lỗ hổng', 'không đáng tin', 'tự cho mình', 'code lạ'], hint: 'Nếu người gửi là kẻ gian thì sao?' },
        { id: 'size', label: 'Dữ liệu nhỏ gọn: 24 bit, 60 lệnh mỗi giây', w: 3, any: ['24 bit', 'nhỏ gọn', 'băng thông', 'encode', '60 lần', 'số nguyên', 'dung lượng', 'gói tin + nhẹ', 'dữ liệu + nhẹ', 'dữ liệu gọn', 'gói tin gọn', 'gói tin + lớn', 'gói tin + to', 'tốn mạng', 'nặng hơn', 'rất nặng', 'quá nặng', 'sẽ nặng', 'gói tin nặng', 'dữ liệu nặng', 'gói tin + phình', 'tốn đường truyền', 'byte', 'quá to', 'gói nhỏ', 'gọn nhẹ', 'serialize'], hint: 'Mỗi giây có bao nhiêu lệnh, mỗi lệnh nặng bao nhiêu?' },
        { id: 'ctx', label: 'Ý nghĩa của nút tùy tình huống trận, chỉ MatchSim biết', w: 3, any: ['tùy tình huống', 'tùy ngữ cảnh', 'tùy trạng thái', 'có bóng', 'giữ bóng', 'matchsim quyết định', 'server quyết định', 'matchsim biết', 'theo trạng thái', 'phụ thuộc trạng thái', 'theo tình huống', 'cầm bóng', 'tùy lúc', 'ý nghĩa khác', 'ý nghĩa + nút', 'cùng nút', 'cùng một nút', 'một nút + lúc', 'matchsim quyết', 'còn khi', 'đang là trường hợp nào', 'tùy tình hình', 'tùy vào', 'trạng thái trận', 'hoàn cảnh', 'không đủ thông tin', 'có lúc là', 'khi thì'], hint: 'Nút J nghĩa là ném hay cướp? Ai biết?' },
      ],
      wrong: [{ any: ['đồng ý vì', 'em đồng ý, vì', 'nên gửi nguyên đối tượng', 'nên để client gửi', 'dạ em đồng ý', 'em đồng ý ạ', 'dạ đồng ý', 'đồng ý với bạn', 'đồng ý với đề nghị', 'em đồng tình', 'em tán thành', 'em ủng hộ', 'em thấy ý đó hay', 'client gửi luôn đối tượng lệnh thì'], fix: 'Đừng đồng ý: server không bao giờ nên chạy hành vi do client gửi lên. Chỉ nhận dữ liệu rồi tự kiểm tra.' }],
      model: 'Em không làm vậy. Thứ nhất là bảo mật: server không được chạy hành vi do client gửi lên, vì người chơi có thể sửa để gian lận. Server chỉ nhận dữ liệu rồi tự kiểm tra. Thứ hai là kích thước: mỗi giây có 60 lệnh, mỗi lệnh hiện chỉ cần 24 bit. Thứ ba, ý nghĩa của nút tùy tình huống: cùng nút J, có bóng là ném, không bóng là cướp, và chỉ MatchSim ở server biết ai đang giữ bóng.',
      memo: 'Mạng chở dữ liệu, server giữ hành vi.',
      follow: [
        { q: 'Vậy nếu server nhận dữ liệu rồi tự dựng thành đối tượng lệnh có `execute()` thì có an toàn không?', points: [
          { id: 'ok', label: 'An toàn được, vì hành vi là code của server', w: 5, any: ['an toàn được', 'vẫn an toàn', 'có an toàn', 'an toàn hơn', 'an toàn rồi', 'code + của server', 'code server', 'server tự tạo', 'server tự dựng', 'hành vi ở server', 'hành vi của server', 'code nằm ở server', 'thì an toàn', 'cũng an toàn', 'là an toàn', 'do server viết', 'server viết', 'code + server', 'ổn về bảo mật', 'ổn về mặt bảo mật', 'không chạy code của client', 'server kiểm soát', 'không nguy hiểm', 'client chỉ gửi dữ liệu', 'client chỉ gửi số', 'không còn rủi ro'], hint: 'Khi đó code trong `execute()` là của ai?' },
          { id: 'cost', label: 'Nhưng thêm class mà chưa có lợi rõ: vẫn cần trạng thái của MatchSim, không cần undo', w: 5, any: ['nhiều class', 'thêm class', 'thêm lớp', 'phức tạp', 'không cần undo', 'chưa cần', 'không có lợi', 'không cần thiết', 'over-engineering', 'chưa đáng', 'đẻ thêm', 'không có undo', 'không dùng undo', 'không cần hoàn tác', 'không lợi', 'rắc rối', 'rườm rà', 'là thừa', 'bị thừa', 'hơi thừa', 'dư thừa', 'thừa thãi', 'thêm mấy class', 'thêm nhiều class', 'thêm vài class', 'thêm các class', 'thêm một đống', 'vài lớp', 'nhiều lớp', 'mỗi hành động một', 'không được gì', 'chẳng được gì', 'tốn công', 'dài dòng', 'không đáng', 'thêm việc', 'vẽ thêm'], hint: 'Được thêm gì so với chuỗi `if` hiện nay?' } ],
          model: 'An toàn được, vì hành vi khi đó là code của server. Nhưng phải thêm nhiều class, mỗi lệnh vẫn phải hỏi trạng thái của MatchSim, mà game không cần undo. Nên hiện chưa đáng làm.' },
      ] },
    { id: 'cmd-v6', level: 'tinh-huong', s: 'replay', q: 'Mạng trễ 200 ms nhưng nhân vật của người chơi vẫn chạy ngay khi bấm phím. Code làm thế nào, và `Intent` giúp gì ở đây?',
      points: [
        { id: 'keep', label: 'Client cất Intent chưa được xác nhận vào _pending', w: 4, any: ['_pending', 'pending', 'chưa xác nhận', 'chưa được xác nhận', 'chưa xử lý', 'danh sách chờ', 'intent + cất', 'intent + giữ lại', 'intent + lưu lại', 'lệnh + giữ lại', 'lệnh + lưu lại', 'lệnh + cất', 'intent + danh sách', 'lưu các intent', 'giữ các intent', 'intent + mảng', 'intent + hàng chờ', 'intent + nhớ', 'lệnh + nhớ', 'các lệnh đã gửi', 'intent đã gửi'], hint: 'Những lệnh server chưa trả lời nằm ở đâu?' },
        { id: 'snap', label: 'Lấy snapshot mới nhất, bỏ lệnh server đã xử lý', w: 3, any: ['snapshot', 'last_seq', 'trạng thái mới', 'trạng thái từ server', 'bỏ các lệnh đã', 'bỏ lệnh đã', 'đã xử lý', 'restore', 'khôi phục', 'server đã tính', 'server tính rồi', 'đã tính rồi', 'bản mới nhất', 'trạng thái server', 'trạng thái chuẩn', 'trạng thái đúng', 'server gửi về', 'server trả về', 'nhận rồi thì bỏ'], hint: 'Khi trạng thái từ server về thì làm gì trước?' },
        { id: 'pred', label: 'Chạy lại phần còn lại bằng predict()', w: 3, any: ['predict', 'dự đoán', 'chạy lại', 'replay', 'áp lại', 'đoán trước', 'tính trước', 'tự tính', 'tự đoán', 'đoán vị trí', 'chạy tiếp', 'tính lại'], hint: 'Các lệnh còn lại được dùng để làm gì?' },
      ],
      wrong: [{ any: ['client tự quyết định kết quả', 'client quyết định điểm', 'client chạy step', 'client gọi step', 'tự quyết định kết quả', 'tự quyết định điểm', 'client tự tính điểm', 'gửi vị trí lên server', 'gửi vị trí + điểm số lên server', 'gửi kết quả lên server'], fix: 'Trận online, client chỉ **dự đoán** vận động viên của mình bằng `predict()`. Bóng, cướp, chặn và điểm do server quyết định.' }],
      model: 'Client không chờ server. Mỗi Intent được đánh số và cất vào _pending. Khi có snapshot mới, client khôi phục trạng thái đó, bỏ các lệnh có số thứ tự không quá last_seq vì server đã xử lý, rồi dự đoán tiếp bằng predict với các lệnh còn lại. Làm được vậy vì thao tác là đối tượng cất giữ được; lời gọi hàm thì đã mất. Client chỉ dự đoán chạy, nhảy và thanh lực của mình; bóng và điểm vẫn theo server.',
      memo: 'Lấy mốc của server, rồi diễn lại phần mình chưa được trả lời.',
      follow: [
        { miss: 'snap', q: 'Nếu quên bỏ các lệnh server đã xử lý thì người chơi thấy gì?', points: [
          { id: 'twice', label: 'Lệnh bị tính hai lần', w: 6, any: ['hai lần', '2 lần', 'bị lặp', 'lặp lại', 'tính trùng', 'chạy trùng', 'gấp đôi', 'cộng dồn', 'thêm một lần nữa', 'thêm lần nữa', 'lần thứ hai', 'cộng thêm', 'tính lại lần nữa', 'bị tính lại', 'chạy lại lần nữa', 'thực hiện lại', 'làm lại lần nữa', 'nhân đôi', 'double', 'tính thêm', 'áp dụng lại', 'bị trùng'], hint: 'Snapshot đã gồm kết quả của các lệnh đó chưa?' },
          { id: 'jump', label: 'Nhân vật chạy lố rồi bị lệch với server', w: 4, any: ['chạy lố', 'đi xa', 'lệch', 'sai vị trí', 'giật', 'vượt', 'nhanh hơn', 'xa hơn', 'quá đà', 'vọt', 'chạy quá', 'đi quá', 'trượt', 'quá xa', 'xa quá', 'nhảy tới', 'nhảy lên phía trước', 'sai chỗ', 'khác server', 'không khớp', 'chạy nhanh', 'kéo về'], hint: 'Vị trí trên màn hình so với server ra sao?' } ],
          model: 'Các lệnh đó bị tính hai lần, vì snapshot đã gồm kết quả của chúng. Nhân vật chạy lố, lệch so với vị trí thật ở server.' },
        { q: 'Dự đoán của client sai thì sao?', points: [
          { id: 'srv', label: 'Server là chuẩn, client theo snapshot', w: 6, any: ['server là', 'theo server', 'server quyết định', 'server đúng', 'snapshot', 'sửa lại theo', 'server luôn', 'server mới là', 'tin server', 'trạng thái server', 'nghe server', 'server mới đúng', 'server làm chuẩn', 'server chuẩn', 'lấy server', 'server nói', 'server thắng', 'theo kết quả server', 'server là đúng'], hint: 'Ai giữ kết quả thật?' },
          { id: 'fix', label: 'Lần snapshot sau tính lại từ mốc mới', w: 4, any: ['tính lại', 'dựng lại', 'điều chỉnh', 'mốc mới', 'dự đoán lại', 'snapshot sau', 'kéo về', 'sửa lại theo', 'tự sửa', 'được sửa', 'đặt lại', 'đoán lại', 'chạy lại', 'chỉnh về', 'chỉnh lại', 'về đúng', 'làm gốc', 'client cập nhật', 'bản sau', 'kế tiếp', 'bị kéo', 'giật về', 'nhảy về', 'quay về', 'trở về', 'tính từ đầu', 'sửa cho khớp'], hint: 'Màn hình tự sửa bằng cách nào?' } ],
          model: 'Server quyết định. Khi snapshot sau về, client dựng lại từ mốc đó rồi dự đoán lại, nên sai lệch được sửa ngay.' },
      ] },
    { id: 'cmd-v7', level: 'phan-bien', kind: 'bay', q: 'Phiếu `Intent` của em chỉ ghi hướng chạy và các nút đang giữ. Nó không có `execute()`, cũng không hoàn tác được. Đó chỉ là gói dữ liệu (DTO), sao em dám gọi là Command?',
      points: [
        { id: 'admit', label: 'Thừa nhận: thiếu execute(), chỉ là áp dụng một phần, gần với DTO', w: 4, any: ['một phần', 'thầy nói đúng', 'đúng là', 'thừa nhận', 'gần với dto', 'không phải command đầy đủ', 'chưa đầy đủ', 'không đầy đủ', 'thiếu execute', 'chưa phải command chuẩn', 'không phải command chuẩn', 'gần như là dto', 'giống dto', 'không có execute', 'không phải một command', 'không phải command hoàn chỉnh', 'chưa hoàn chỉnh', 'không hoàn chỉnh', 'em đồng ý là', 'thầy đúng', 'công nhận', 'em nhận là', 'chỉ là dto', 'chưa chuẩn', 'không chuẩn', 'chưa đủ', 'thiếu undo', 'biến thể', 'em công nhận', 'chỉ là gói dữ liệu', 'chỉ ghi dữ liệu', 'chỉ chở dữ liệu'], hint: 'Phần nào trong lời thầy là đúng?' },
        { id: 'keep', label: 'Phần giữ được: thao tác thành đối tượng, xếp hàng, đánh số, chạy lại', w: 4, any: ['xếp hàng', 'hàng đợi', 'queue', '_pending', 'pending', 'chạy lại', 'chạy sau', 'yêu cầu thành đối tượng', 'thao tác thành đối tượng', 'cất', 'số thứ tự', 'đánh số', 'thành object', 'thành một object', 'thành một đối tượng', 'giữ lại + chạy', 'lưu lại', 'để sau', 'thực hiện sau', 'giữ lại', 'lát sau', 'xử lý sau', 'chờ tới lượt', 'tới lượt', 'đối tượng cất được', 'thành phiếu', 'ra phiếu', 'gửi đi', 'nằm chờ', 'lát nữa'], hint: 'Ý tưởng nào của Command vẫn có mặt trong code?' },
        { id: 'where', label: 'Việc thật nằm ở MatchSim: trận đấu đọc phiếu rồi tự quyết định', w: 2, any: ['matchsim', 'match sim', 'bên nhận', 'receiver', 'tự diễn giải', '_start_action', 'trận đấu tự xử lý', 'nơi nhận', 'bên xử lý'], hint: 'Phiếu không tự làm, vậy ai làm?' },
      ],
      wrong: [
        { any: ['vẫn là command đầy đủ', 'vẫn là command chuẩn', 'chính là command chuẩn', 'vẫn là command hoàn chỉnh', 'hoàn toàn đúng chuẩn', 'đã đúng chuẩn', 'vẫn đúng chuẩn'], fix: 'Đừng cố nhận đầy đủ. Code cho thấy không có `execute()`, và chính báo cáo cũng ghi “một phần”.' },
        { any: ['encode là execute', 'encode chính là execute', 'has là execute'], fix: '`encode()` chỉ đóng gói dữ liệu, không thực thi lệnh.' },
      ],
      model: 'Thầy nói đúng: Intent không có execute và không hoàn tác được. Xét riêng class này thì nó gần với một DTO, tức là object chỉ chở dữ liệu. Vì vậy báo cáo chỉ ghi áp dụng một phần. Nhóm em nhắc tới Command vì thao tác được ghi thành một object: nó được đánh số, gửi đi, xếp hàng ở server, tới lượt mới được đọc. Việc thật nằm ở MatchSim, trận đấu đọc phiếu rồi tự quyết định làm gì. Ở Command chuẩn thì lệnh tự làm việc đó bằng execute.',
      memo: 'Nhận phần thiếu trước, rồi chỉ phần còn giữ được.',
      follow: [
        { miss: 'keep', q: 'Nếu bỏ chữ Command đi, em mất gì khi giải thích đoạn code này?', points: [
          { id: 'idea', label: 'Mất ý chính: yêu cầu được cất lại, tách lúc tạo khỏi lúc chạy', w: 10, any: ['cất', 'xếp hàng', 'hàng đợi', 'lúc tạo', 'lúc chạy', 'chạy sau', 'chạy lại', 'tách thời điểm', 'thời điểm', 'giữ lại', 'lưu lại', 'lúc khác', 'lưu thành', 'để dành', 'chạy trễ', 'xử lý sau', 'thực hiện sau', 'lúc thực hiện', 'lúc phát', 'trì hoãn', 'tách việc tạo', 'hàng chờ', 'queue'], hint: '`Intent` được tạo lúc nào và chạy lúc nào?' } ],
          model: 'Mất ý chính là yêu cầu được cất lại: lúc tạo lệnh và lúc chạy lệnh tách rời nhau, nên mới xếp hàng và chạy lại được.' },
        { q: 'Muốn biến nó thành Command chuẩn thì phải sửa gì, và có nên không?', points: [
          { id: 'how', label: 'Thêm interface có execute(), mỗi hành động một class giữ Receiver', w: 6, any: ['execute', 'mỗi hành động', 'mỗi thao tác', 'class riêng', 'lớp riêng', 'interface command', 'concretecommand', 'giữ receiver', 'giữ matchsim', 'mỗi cái một class', 'từng hành động', 'mỗi nút', 'mỗi lệnh một', 'tách thành từng class', 'thêm undo'], hint: 'So với sơ đồ chuẩn thì thiếu những gì?' },
          { id: 'no', label: 'Không nên lúc này: phức tạp hơn, không cần undo', w: 4, any: ['không nên', 'chưa nên', 'không cần', 'chưa cần', 'phức tạp', 'không đáng', 'chưa đáng', 'rườm rà', 'dài dòng', 'đâu có cần', 'là thừa', 'bị thừa', 'hơi thừa', 'dư thừa', 'thừa thãi', 'không lợi', 'chưa có lợi', 'tốn công', 'nặng nề', 'thêm việc', 'nhiều class', 'chưa tới mức', 'để sau'], hint: 'Game được lợi gì?' } ],
          model: 'Phải thêm interface có execute, và mỗi hành động là một class giữ tham chiếu tới MatchSim. Em thấy chưa nên: code phức tạp hơn mà game không cần undo.' },
      ] },
    { id: 'cmd-v8', level: 'phan-bien', q: 'Tài liệu thiết kế của chính dự án ghi Command là pattern “hoãn lại”, còn các nguồn điều khiển thì ghi là Strategy. Báo cáo lại nói Command. Em giải thích mâu thuẫn này thế nào?',
      points: [
        { id: 'str', label: 'Nguồn điều khiển (LocalInput, AIInput) là Strategy: thay nhau, cùng intent()', w: 4, any: ['nguồn điều khiển + strategy', 'localinput + strategy', 'aiinput + strategy', 'nguồn + strategy', 'bên tạo + strategy', 'thay nhau', 'thay thế nhau', 'nguồn điều khiển + thay', 'đổi cho nhau', 'thay cho nhau', 'đổi qua lại', 'đổi qua đổi lại', 'thay qua lại', 'thay được', 'hoán đổi', 'cùng phương thức intent', 'cùng hàm intent', 'tạo ra intent + strategy'], hint: '`LocalInput` và `AIInput` thay cho nhau được. Đó là pattern nào?' },
        { id: 'cmd', label: 'Intent, thứ đi giữa hai bên, mới giống Command', w: 3, any: ['intent + command', 'intent + lệnh', 'intent + yêu cầu', 'intent + xếp hàng', 'thứ được tạo ra', 'intent là thứ', 'báo cáo + intent', 'gói dữ liệu + command', 'bản thân intent'], hint: 'Vậy cái gì trong báo cáo được gọi là Command?' },
        { id: 'def', label: 'Phần hoãn lại là chuyện khác: hiệu ứng hội thoại/nhiệm vụ', w: 3, any: ['hội thoại', 'nhiệm vụ', 'dialogue', 'quest', 'hiệu ứng', 'effect', 'pd-007', 'tính năng khác', 'chỗ khác', 'việc khác', 'phần thưởng', 'chưa làm', 'cho tính năng'], hint: 'Command bị hoãn trong tài liệu là để làm tính năng nào?' },
      ],
      wrong: [{ any: ['tài liệu bị sai', 'tài liệu ghi nhầm', 'tài liệu cũ rồi', 'do tài liệu sai', 'vì tài liệu sai', 'tại tài liệu sai', 'dạ tài liệu sai', 'tài liệu ghi sai', 'tài liệu viết sai', 'tài liệu sai rồi', 'tài liệu đã cũ'], fix: 'Đừng đổ cho tài liệu. Tài liệu nói về **nguồn tạo lệnh** và về hiệu ứng hội thoại; báo cáo nói về **bản thân `Intent`**.' }],
      model: 'Hai tài liệu nói về hai thứ khác nhau. Trong quyết định PD-045, Strategy là các nguồn điều khiển: LocalInput và AIInput thay nhau vì cùng có phương thức intent. Báo cáo nói về Intent, thứ được tạo ra và đi giữa hai bên; nó được xếp hàng và chạy sau nên giống Command một phần. Còn Command bị hoãn trong tài liệu là cho hiệu ứng hội thoại, một tính năng khác; riêng phần thưởng nhiệm vụ thì dự án đã chọn trường dữ liệu thay cho Command. Em thừa nhận tài liệu dự án không gọi Intent là Command, đó là cách nhìn của báo cáo.',
      memo: 'Người viết phiếu là Strategy, tờ phiếu là Command.',
      follow: [
        { miss: 'str', q: '`LocalInput` và `AIInput` có phải Strategy đúng chuẩn không?', points: [
          { id: 'same', label: 'Đúng ý tưởng: cùng intent(), thay nhau được', w: 5, any: ['cùng intent', 'cùng phương thức', 'thay nhau', 'thay thế', 'thay được', 'cùng một hàm', 'cùng hàm', 'đều + hàm intent', 'đều có intent', 'đổi cho nhau', 'đổi qua lại', 'cùng cách gọi', 'người hay máy', 'hoán đổi', 'cùng chung hàm', 'giống nhau về cách gọi', 'cùng một phương thức', 'hàm intent giống', 'gọi như nhau'], hint: 'Điểm chung giữa hai class là gì?' },
          { id: 'miss', label: 'Thiếu class cha/interface chung, dùng duck typing', w: 5, any: ['duck typing', 'class cha', 'lớp cha', 'không có interface', 'kiểu chung', 'không có kiểu cha', 'thiếu interface', 'variant', 'chưa có interface', 'không kế thừa chung', 'không kế thừa', 'lớp trừu tượng', 'class trừu tượng', 'kiểu cha', 'interface chung', 'chưa có lớp chung', 'không có lớp', 'chưa có lớp', 'không có class chung', 'base class', 'không extends', 'tên hàm giống', 'thiếu lớp'], hint: 'Hai class có kế thừa từ một kiểu chung không?' } ],
          model: 'Đúng về ý tưởng: cả hai có cùng phương thức intent nên thay nhau được. Nhưng chưa có class cha chung; VersusScreen gọi theo duck typing. Báo cáo đã đề xuất thêm class cha.' },
        { q: 'Vì sao dự án không dùng Command cho phần thưởng nhiệm vụ?', points: [
          { id: 'data', label: 'Chỉ có vài loại, dùng trường dữ liệu là đủ', w: 7, any: ['trường dữ liệu', 'thuộc tính', 'field', 'dữ liệu là đủ', 'vài loại', 'ba loại', 'ít loại', 'give_items', 'questobjective', 'set_flags', 'đơn giản', 'mấy kiểu', 'mấy loại', 'vài kiểu', 'bật cờ', 'bằng data', 'dùng data', 'resource', 'khai báo thẳng', 'file dữ liệu', 'vài hiệu ứng', 'chỉ có vài', 'chỉ có ba', 'ít trường hợp', 'dữ liệu nhiệm vụ', 'nhu cầu nhỏ', 'cho đồ'], hint: '`QuestObjective` khai báo phần thưởng bằng gì?' },
          { id: 'cost', label: 'Thêm class lệnh là thừa', w: 3, any: ['nhiều class', 'thêm class', 'phức tạp', 'không cần', 'chưa cần', 'nhiều kiểu', 'over-engineering', 'rườm rà', 'là thừa', 'bị thừa', 'hơi thừa', 'dư thừa', 'thừa thãi', 'thừa ra', 'hơi dư', 'bị dư', 'thêm vài lớp', 'thêm lớp', 'nhiều lớp', 'chưa tới mức', 'tốn công', 'không đáng', 'chưa đáng', 'vẽ thêm', 'không lợi', 'không được thêm gì'], hint: 'Nếu dùng Command thì phải thêm gì?' } ],
          model: 'Vì chỉ có ba loại: cho đồ, lấy đồ, bật cờ. Nhóm dùng các trường dữ liệu trong QuestObjective và QuestTracker tự áp dụng. Thêm một class lệnh cho mỗi loại là thừa.' },
      ] },
  ],

  cheat: {
    say: 'Trận bóng rổ 1v1. Mỗi nhịp, thao tác của người chơi được ghi thành một object `Intent` (Command). Chơi qua mạng thì `ServerMatch` xếp hàng nó (Invoker). `MatchSim` đọc rồi thay đổi trận đấu (Receiver).',
    keys: ['`Intent` = lệnh chỉ có dữ liệu: `move`, `buttons`, `seq`', '`advance()` → `input()` → `tick()` → `step()`', '`seq` để bỏ trùng; `_pending` để dự đoán lại'],
    admit: 'Chỉ một phần: không `execute()`, không undo, `Intent` không biết Receiver. Thêm hành động mới vẫn phải sửa `MatchSim`.',
    trap: '“Đó chỉ là DTO, đâu phải Command?” → Đúng là thiếu `execute()`, nên nhóm em chỉ nhận một phần. Phần giữ được là thao tác thành một object: đánh số, cất lại và xếp hàng được.',
  },
};
