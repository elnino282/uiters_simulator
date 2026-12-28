const M = 'game/scripts/minigames/';
const BB = M + 'basketball/';
const SIM = BB + 'core/match_sim.gd';
const ATH = BB + 'core/athlete_state.gd';
const CLI = BB + 'net/match_client.gd';
const SRV = BB + 'net/server_match.gd';

export default {
  id: 'memento',
  name: 'Memento',
  group: 'Behavioral',
  level: 'Biến thể',
  report: '7.2.6',
  where: 'Trạng thái trận bóng rổ 1v1 trực tuyến',
  allow: ['Originator', 'Caretaker', 'Memento'],
  one: 'Đối tượng tự chụp trạng thái của mình thành một bản lưu để sau này tự khôi phục; nơi cất giữ bản lưu không cần biết bên trong có gì.',
  ask: 'Muốn quay lại trạng thái trước đó. Ai chụp, ai giữ, ai được phép đọc?',

  snippets: {
    snap: { file: SIM, start: 319, end: 344, has: 'The whole match as bytes', title: 'MatchSim.snapshot(): trận đấu tự ghi mình thành dãy byte' },
    rest: { file: SIM, start: 347, end: 377, has: 'func restore', title: 'MatchSim.restore(): đọc lại theo đúng thứ tự đã ghi' },
    athWrite: { file: ATH, start: 54, end: 69, has: 'func write', title: 'AthleteState.write(): vận động viên tự ghi phần của mình' },
    athRead: { file: ATH, start: 72, end: 93, has: 'func read', title: 'AthleteState.read(): đọc cùng thứ tự với write()' },
    send: { file: SRV, start: 403, end: 409, has: 'func _send_snapshots', title: 'ServerMatch._send_snapshots(): chụp một lần, gửi cho mọi người' },
    keep: { file: CLI, start: 103, end: 122, has: 'func on_snapshot', title: 'MatchClient.on_snapshot(): cất bản lưu, tối đa 12 bản' },
    view: { file: CLI, start: 163, end: 178, has: 'func _show', title: 'MatchClient._show(), nửa đầu: vẽ đối thủ và bóng từ bản cũ hơn' },
    own: { file: CLI, start: 181, end: 194, has: 'own athlete', title: 'MatchClient._show(), nửa sau: khôi phục rồi dự đoán nhân vật của mình' },
    back: { file: SRV, start: 278, end: 287, has: 'func rejoin', title: 'ServerMatch.rejoin(): người rớt mạng quay lại' },
    football: { file: M + 'head_football/net/football_snapshot.gd', start: 6, end: 17, has: 'static func encode', title: 'FootballSnapshot: bóng đá làm khác, một class ngoài đọc từng thuộc tính' },
    drill: { file: M + 'pingpong/view/pingpong_drill_screen.gd', start: 98, end: 103, has: 'func _set_up', title: 'Màn tập bóng bàn: chụp vợt, tạo trận mới, khôi phục vợt' },
    test: { file: 'game/tests/match_sim_test.gd', start: 174, end: 182, has: 'var first', title: 'Bài test: khôi phục sang MatchSim khác rồi chơi tiếp y hệt' },
    docs: { file: 'docs/DESIGN_RATIONALE.md', start: 54, end: 54, has: 'Not used', title: 'DESIGN_RATIONALE.md: dòng nói Memento “Not used”' },
  },

  stage1: {
    problem: {
      story: 'Một ứng dụng chỉnh ảnh cần nút Hoàn tác. Lập trình viên cho class lịch sử tự chép từng thuộc tính của ảnh: độ sáng, độ mờ, danh sách nhãn dán. Muốn chép được thì mọi thuộc tính phải `public`. Tuần sau ảnh có thêm viền, và nút Hoàn tác quên mất viền.',
      pains: [
        '`EditHistory` phải biết ảnh có những gì. Ảnh thêm khung viền thì phải sửa cả `EditHistory`.',
        'Các thuộc tính của `Photo` (nhiều sách gọi là “trường”) phải để mở cho class khác đọc và gán. Vậy là mất **đóng gói** (encapsulation): ai cũng gán bậy được.',
        'Ảnh và bản lưu dùng chung một danh sách. Sửa ảnh là bản lưu hỏng theo.',
      ],
      before: `class Photo {
  public int light, blur;
  public List<String> stickers = new ArrayList<>();
}

class EditHistory {
  int light, blur; List<String> stickers;

  void backup(Photo p) {          // biết hết ruột của Photo
    light = p.light; blur = p.blur;
    stickers = p.stickers;        // lỗi: dùng chung danh sách
  }
  void undo(Photo p) {
    p.light = light; p.blur = blur; p.stickers = stickers;
  }
}`,
    },
    idea: [
      'Tấm ảnh biết rõ nhất mình có gì. Vậy để **chính nó** tự chụp và tự khôi phục. Vai này tên là Originator.',
      'Bản chụp (hay bản lưu) là một object riêng, tên là **Memento**. Nó phải là bản sao, không dùng chung danh sách với ảnh.',
      'Một object khác giữ bản chụp và quyết định lúc nào đưa lại. Vai này tên là **Caretaker**, nghĩa là người trông giữ.',
      'Caretaker chỉ cầm, không mở. Với nó, bản chụp là một hộp kín (tiếng Anh gọi là opaque).',
    ],
    analogy: {
      text: 'Bạn gửi vali có khóa ở quầy lễ tân khách sạn. Lễ tân dán số thẻ, cất vào kho, khi bạn quay lại thì trả đúng cái đó. Họ không biết trong vali có gì, chỉ bạn mở được. Khác một điểm: memento là bản sao, đối tượng gốc vẫn dùng tiếp.',
      map: [['Bạn, chủ vali', 'Originator'], ['Vali có khóa', 'Memento'], ['Quầy lễ tân', 'Caretaker'], ['Số thẻ dán bên ngoài', 'nhãn Caretaker được đọc']],
    },
    after: `class Photo {                              // Originator
  private int light, blur;
  private List<String> stickers = new ArrayList<>();

  interface Snapshot {}                    // Caretaker chỉ thấy kiểu này
  private record State(int light, int blur, List<String> stickers)
      implements Snapshot {}               // Memento

  Snapshot save() { return new State(light, blur, List.copyOf(stickers)); }
  void restore(Snapshot s) {
    State old = (State) s;
    light = old.light(); blur = old.blur();
    stickers = new ArrayList<>(old.stickers());
  }
}

class EditHistory {                        // Caretaker
  private final Deque<Photo.Snapshot> past = new ArrayDeque<>();
  void backup(Photo p) { past.push(p.save()); }
  void undo(Photo p) { if (!past.isEmpty()) p.restore(past.pop()); }
}`,
    afterNote: 'Thêm khung viền thì chỉ sửa bên trong `Photo`. `EditHistory` giữ nguyên, vì nó không biết trong ảnh có gì. Muốn lùi nhiều bước thì cất nhiều bản chụp thay vì một.',
    uml: {
      nodes: [
        { id: 'care', kind: 'class', role: 'Caretaker', name: 'EditHistory', members: ['- old: Snapshot', '+ backup(p)', '+ undo(p)'], x: 0, y: 0, tip: 'Là Nam trong câu chuyện. Nó giữ bản chụp, quyết định lúc nào chụp và lúc nào đưa lại. Nó không đọc bên trong.' },
        { id: 'org', kind: 'class', role: 'Originator', name: 'Photo', members: ['- light: int', '- stickers: List<String>', '+ addSticker(name)', '+ save(): Snapshot', '+ restore(s)'], x: 2, y: 0, tip: 'Tấm ảnh, chủ của trạng thái. Chỉ class này biết chép gì vào bản chụp và đọc lại ra sao.' },
        { id: 'mem', kind: 'data', role: 'Memento', name: 'Snapshot', members: ['- light: int', '- stickers: List<String>'], x: 1, y: 1, tip: 'Cái hộp kín. Nó chỉ chứa dữ liệu, không tự làm việc gì. Mọi thuộc tính đều private. Vì nó viết bên trong Photo nên Photo đọc được.' },
      ],
      edges: [
        { from: 'care', to: 'org', kind: 'depend', label: 'save, restore', tip: 'EditHistory nhận một Photo qua tham số, nhờ nó tự chụp hoặc tự khôi phục. Nó không giữ Photo lại.' },
        { from: 'care', to: 'mem', kind: 'aggregate', label: 'old', tip: 'EditHistory có một Snapshot. Nó chỉ cầm, vì mọi thuộc tính bên trong đều là private.' },
        { from: 'org', to: 'mem', kind: 'depend', label: 'tạo, đọc', tip: 'Chỉ Photo tạo Snapshot và đọc bên trong. Tạo xong thì đưa ra ngoài, không giữ lại.' },
      ],
    },
    seq: {
      title: 'Dán thử chiếc mũ rồi bấm Hoàn tác',
      actors: [{ id: 'cl', name: 'Main' }, { id: 'h', name: 'EditHistory' }, { id: 'p', name: 'Photo' }, { id: 's', name: 'Snapshot' }],
      steps: [
        { from: 'cl', to: 'h', msg: 'backup(photo)', text: 'Trước khi sửa ảnh, `Main` yêu cầu lưu lại.' },
        { from: 'h', to: 'p', msg: 'save()', text: '`EditHistory` không tự chép. Nó nhờ tấm ảnh tự chụp.' },
        { from: 'p', to: 's', msg: 'new Snapshot()', text: 'Tấm ảnh tạo một hộp mới, chép độ sáng và chép **bản sao** của danh sách nhãn dán vào.' },
        { from: 'p', to: 'h', msg: 'snapshot', ret: true, text: 'Mũi tên nét đứt là trả về. `EditHistory` nhận hộp kín và cất vào `old`.' },
        { from: 'cl', to: 'p', msg: 'addSticker("mũ")', text: 'Dán thử chiếc mũ. Ảnh đổi, bản chụp không đổi.' },
        { from: 'cl', to: 'h', msg: 'undo(photo)', text: 'Thấy xấu nên bấm hoàn tác.' },
        { from: 'h', to: 'p', msg: 'restore(old)', text: '`EditHistory` đưa nguyên cái hộp cho tấm ảnh.' },
        { from: 'p', to: 's', msg: 'đọc light, stickers', text: 'Chỉ tấm ảnh mở hộp ra đọc. Nó chép lại từng thứ và về đúng như lúc trước.' },
      ],
    },
    principles: [
      ['Encapsulation', 'Trạng thái ra ngoài để cất, nhưng cách đọc nó vẫn nằm trong Originator.'],
      ['Single Responsibility', 'Originator lo nghiệp vụ và cách chụp; Caretaker lo giữ bao nhiêu bản, bỏ bản nào.'],
      ['Tách phần thay đổi', 'Thêm thuộc tính mới chỉ sửa Originator, Caretaker đứng yên.'],
    ],
    pros: ['Lưu được trạng thái mà các thuộc tính vẫn để `private`.', 'Quay lại được cả khi không có cách tính ngược. Ví dụ ảnh đã làm mờ thì không tính ra ảnh nét được.', 'Class gốc gọn hơn, vì việc giữ các bản cũ do Caretaker lo.'],
    cons: ['Object lớn hoặc chụp quá thường xuyên thì tốn bộ nhớ và thời gian.', 'Caretaker phải biết lúc nào nên bỏ bản cũ.', 'Muốn giấu thật sự thì ngôn ngữ phải hỗ trợ. Java có `private`, còn GDScript thì không.'],
    avoid: 'Trạng thái rất lớn mà phải chụp liên tục. Hoặc việc đã làm dễ làm ngược lại, ví dụ cộng 5 thì trừ 5. Khi đó chỉ lưu phần thay đổi, hoặc dùng Command, sẽ nhẹ hơn.',
    recall: [
      ['Ba vai trò của Memento là gì, ai được đọc bản chụp?', 'Originator tự chụp và tự đọc. Memento là bản chụp. Caretaker chỉ giữ và đưa lại. Chỉ Originator được đọc.'],
      ['Vì sao hoàn tác việc “làm mờ ảnh” nên dùng Memento hơn Command?', 'Ảnh đã mờ thì không tính ra ảnh nét được, nên không có việc làm ngược lại. Chỉ còn cách trả lại bản đã chụp từ trước. Nếu vẫn dùng Command thì lệnh cũng phải giữ một bản chụp như vậy.'],
    ],
    feynman: {
      q: 'Giải thích Memento cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng chuyện tấm ảnh). Nói rõ: cái gì được lưu, ai giữ, ai mới đọc được, dùng lại lúc nào.',
      points: [
        { id: 'save', label: 'Có trạng thái được lưu lại tại một thời điểm', w: 3, any: ['lưu lại', 'lưu', 'ghi lại', 'chụp', 'chép lại', 'sao lưu', 'bản sao', 'save', 'backup', 'cất'], hint: 'Trước khi thay đổi, bạn làm gì với tình trạng hiện tại?' },
        { id: 'keep', label: 'Người giữ không biết bên trong có gì', w: 4, any: ['không biết', 'không đọc', 'không mở', 'không xem', 'không được xem', 'không được mở', 'không hiểu', 'niêm phong', 'dán kín', 'giữ hộ', 'giữ giúp', 'cất giúp', 'cất hộ', 'chỉ giữ'], hint: 'Người giữ bản lưu có được mở ra xem không?' },
        { id: 'back', label: 'Dùng bản lưu để quay về như cũ', w: 3, any: ['quay lại', 'quay về', 'trở lại', 'trở về', 'khôi phục', 'như cũ', 'làm lại từ', 'về đúng', 'phục hồi', 'hoàn tác', 'restore'], hint: 'Bản lưu được dùng khi nào, để làm gì?' },
      ],
      model: 'Tôi đang xếp mô hình và sợ làm hỏng. Tôi ghi lại vị trí từng khối bằng ký hiệu của riêng mình, cho vào phong bì rồi nhờ em giữ giúp. Em không biết trong đó viết gì. Xếp hỏng, tôi xin lại phong bì, tự đọc ký hiệu và xếp trở về như cũ.',
    },
    cite: [
      { hf: 624, key: 'return an object to one of its previous states', note: 'khi nào dùng Memento' },
      { hf: 625, key: 'maintaining the key object', note: 'hai mục tiêu: lưu và giữ đóng gói' },
      { hf: 625, key: 'has no access to the memento', note: 'nơi giữ bản lưu không đọc được dữ liệu' },
      { hf: 625, key: 'time consuming', note: 'nhược điểm: lưu và khôi phục có thể tốn thời gian' },
      { hf: 625, key: 'consider using serialization', note: 'gợi ý dùng serialization để lưu trạng thái' },
    ],
  },

  stage2: {
    image: { file: 'versus-online.webp', alt: 'Trận bóng rổ 1v1 trực tuyến giữa hai người chơi, góc trên bên phải hiện độ trễ 17 ms', cap: 'Trận 1v1 trực tuyến. Màn hình này được dựng lại từ các bản chụp server gửi tới.' },
    feature: 'Trận bóng rổ 1v1 chạy thật ở server, 60 nhịp mỗi giây. Cứ 3 nhịp server chụp cả trận thành một dãy byte và gửi đi. Client cất tối đa 12 bản, dùng bản cũ hơn để vẽ đối thủ và bóng cho mượt, dùng bản mới nhất để sửa vị trí nhân vật của mình.',
    why: 'Trạng thái trận đấu có hàng chục giá trị: đồng hồ, tỉ số, bóng, hai vận động viên. Cần chuyển **trọn** trạng thái mà không bắt tầng mạng biết từng giá trị. Vì vậy `MatchSim` tự ghi bằng `snapshot()` và tự đọc bằng `restore()`; nơi khác chỉ cầm dãy byte.',
    roles: [
      { role: 'Originator', cls: 'MatchSim', file: SIM, duty: 'Là trận đấu. Tự ghi trạng thái bằng `snapshot()`, tự đọc lại bằng `restore()`. Phần của từng vận động viên thì nhờ `AthleteState`.' },
      { role: 'Memento', cls: 'PackedByteArray', file: SIM, duty: 'Dãy byte chứa cả trận đấu ở một nhịp. Đây là kiểu có sẵn của Godot. Game không có class Memento riêng.' },
      { role: 'Caretaker', cls: 'MatchClient', file: CLI, duty: 'Nằm ở máy người chơi. Giữ tối đa 12 bản trong `_snapshots`, chọn bản nào và lúc nào đưa lại cho `MatchSim`.' },
      { role: 'Client (phía server)', cls: 'ServerMatch', file: SRV, duty: 'Nằm ở server. Cứ 3 nhịp thì yêu cầu chụp một lần, rồi gửi cho người chơi và người xem.' },
    ],
    uml: {
      nodes: [
        { id: 'care', kind: 'class', role: 'Caretaker', name: 'MatchClient', file: CLI, members: ['- _snapshots: Array', '- _pending: Array[Intent]', '+ on_snapshot()', '- _show()'], x: 1, y: 0, tip: 'Mỗi phần tử của `_snapshots` gồm số nhịp, dãy byte và số thao tác server đã tính tới. Nó nhìn số nhịp để chọn bản, không đọc dãy byte.' },
        { id: 'mem', kind: 'data', role: 'Memento', name: 'PackedByteArray', file: SIM, members: [], x: 2, y: 0, tip: 'Cả trận 1v1 nằm trong 209 byte. Thật ra code nào cũng đọc được các byte này. “Không mở ra” chỉ là quy ước.' },
        { id: 'srv', kind: 'class', role: 'Client (server)', name: 'ServerMatch', file: SRV, members: ['+ sim: MatchSim', '- _send_snapshots()', '- _send_started()'], x: 0, y: 1, tip: 'Chạy trận thật. Cứ 3 nhịp (`SNAPSHOT_EVERY`) thì gọi `sim.snapshot()` một lần, rồi gửi cùng dãy byte đó cho mọi người.' },
        { id: 'sim', kind: 'class', role: 'Originator', name: 'MatchSim', file: SIM, members: ['+ snapshot()', '+ restore(bytes)', '+ predict()', '+ step()'], x: 1, y: 1, tip: 'Một class dùng ở cả hai phía. Server có một object chạy trận thật. Máy người chơi có ba object: `sim` để vẽ, `_next` giữ bản kế tiếp, `_latest` giữ bản mới nhất.' },
        { id: 'rule', kind: 'class', role: 'Phần trạng thái', name: 'MatchRules', file: BB + 'core/match_rules.gd', members: ['+ write(buffer)', '+ read(buffer)', '+ score'], x: 2, y: 1, tip: 'Luật trận: tỉ số, đồng hồ, hiệp phụ. Tự ghi và tự đọc phần của mình.' },
        { id: 'ath', kind: 'class', role: 'Phần trạng thái', name: 'AthleteState', file: ATH, members: ['+ write(buffer)', '+ read(buffer)', '+ last_seq'], x: 1, y: 2, tip: 'Một vận động viên: vị trí, tốc độ, động tác, thể lực. `last_seq` là số thứ tự của thao tác cuối cùng mà server đã tính.' },
      ],
      edges: [
        { from: 'care', to: 'mem', kind: 'aggregate', label: '_snapshots', tip: 'Giữ tối đa 12 bản (`SNAPSHOTS_KEPT`), tức khoảng 0,6 giây của trận.' },
        { from: 'care', to: 'sim', kind: 'compose', label: 'sim, _next, _latest', tip: '`MatchClient` tự tạo ba `MatchSim` trong `_init()`, tức hàm tạo của GDScript. Sau đó nó gọi `restore()` trên chúng.' },
        { from: 'sim', to: 'mem', kind: 'depend', label: 'ghi, đọc', tip: 'Chỉ `MatchSim` và các phần của nó biết byte nào nghĩa là gì.' },
        { from: 'srv', to: 'sim', kind: 'compose', label: 'sim', tip: 'Trận chính thức. Bản chụp nào gửi đi cũng lấy từ object này.' },
        { from: 'sim', to: 'rule', kind: 'compose', label: 'rules', tip: 'Khi chụp, `MatchSim` gọi `rules.write(buffer)` để luật trận tự ghi phần của nó.' },
        { from: 'sim', to: 'ath', kind: 'compose', label: 'athletes', tip: 'Khi chụp, `MatchSim` gọi `athlete.write(buffer)` cho từng vận động viên.' },
      ],
    },
    seq: {
      title: 'Từ bản chụp ở server đến màn hình của client',
      actors: [{ id: 's', name: 'ServerMatch' }, { id: 'a', name: 'MatchSim (server)' }, { id: 'c', name: 'MatchClient' }, { id: 'b', name: 'MatchSim (client)' }],
      steps: [
        { from: 's', to: 'a', msg: 'snapshot()', text: 'Cứ 3 nhịp, server nhờ trận đấu tự chụp. Cả trận nằm gọn trong 209 byte.', code: { s: 'send', a: 404, b: 404 } },
        { from: 's', to: 'c', msg: 'on_snapshot(ack, tick, bytes)', text: 'Gửi dãy byte qua mạng. Số nhịp (`tick`) và số thao tác đã tính (`ack`) đi kèm bên ngoài, như nhãn dán trên hộp. Sơ đồ lược bớt phần truyền mạng.', code: { s: 'send', a: 405, b: 409 } },
        { from: 'c', to: 'c', msg: '_snapshots.append(…)', text: 'Máy người chơi cất bản mới. Quá 12 bản thì bỏ bản cũ nhất. Nó không đọc dãy byte.', code: { s: 'keep', a: 116, b: 118 } },
        { from: 'c', to: 'b', msg: 'sim.restore(bản cũ hơn)', text: 'Mỗi giây chỉ có 20 bản chụp, còn màn hình cần 60 hình. Vì vậy đối thủ và bóng được vẽ trễ 6 nhịp, tức 100 mili giây. Nhờ trễ, thường có sẵn một bản trước (`sim`) và một bản sau (`_next`). Vị trí vẽ ra nằm giữa hai bản cho mượt, gọi là nội suy.', code: { s: 'view', a: 169, b: 172 } },
        { from: 'c', to: 'b', msg: '_latest.restore(bản mới nhất)', text: '`_latest` là trận đấu dùng để tính nhân vật của bạn. Ở nhịp trước, máy bạn đã đoán thêm vài bước trên nó. Giờ nó bỏ phần đoán đó, quay về bản chụp gần nhất của server. Hai bước nữa máy sẽ đoán lại.', code: { s: 'own', a: 182, b: 182 } },
        { from: 'c', to: 'c', msg: '_pending.pop_front()', text: '`Intent` là thao tác của người chơi trong một nhịp. Cái nào server đã tính rồi thì bỏ, dựa vào `last_seq` vừa đọc được.', code: { s: 'own', a: 184, b: 185 } },
        { from: 'c', to: 'b', msg: '_latest.predict(own, …)', text: 'Thao tác nào server chưa trả lời thì tính trước trên máy mình, tối đa 30 cái. Nhờ vậy bấm phím là nhân vật phản hồi ngay.', code: { s: 'own', a: 186, b: 187 } },
        { from: 'c', to: 'b', msg: 'own.write → shown.read', text: 'Chép riêng nhân vật của bạn từ `_latest` sang `sim` để vẽ. Cách chép vẫn là ghi ra rồi đọc lại.', code: { s: 'own', a: 188, b: 192 } },
      ],
    },
    walk: [
      { s: 'snap', text: 'Trận đấu ghi từng giá trị theo một thứ tự cố định. Trong dãy byte không có tên thuộc tính nào. Muốn biết byte nào là gì thì phải dựa vào **vị trí**.', notes: [
        { line: 325, has: 'rules.write(buffer)', t: 'Luật trận tự ghi phần của mình. `MatchSim` không cần biết bên trong `MatchRules` có gì.' },
        { line: 324, has: 'rng.state', t: '`rng` là bộ sinh số ngẫu nhiên. Lưu cả nó thì khi chạy tiếp, các số ngẫu nhiên ra giống hệt trận gốc.' } ] },
      { s: 'rest', text: 'Đọc đúng thứ tự và đúng cỡ đã ghi. Ghi bằng `put_u32` thì đọc bằng `get_u32`. Hàm này không kiểm tra dãy byte có đúng độ dài hay đúng phiên bản không.', notes: [
        { line: 370, has: 'var flags', t: 'Sáu giá trị, mỗi cái chỉ có hai khả năng, được gói chung vào một byte cho gọn.' } ] },
      { s: 'keep', text: 'Caretaker cất bản chụp. Nó chỉ nhìn `tick` đứng cạnh dãy byte. Bản tới muộn thì bỏ, bản trùng nhịp thì thay, và chỉ giữ 12 bản gần nhất.', notes: [
        { line: 116, has: '[tick, bytes, ack_seq]', t: 'Ba phần tử: nhãn, hộp kín, nhãn. Lúc vẽ, `_show()` chỉ dùng số nhịp và dãy byte.' } ] },
      { s: 'own', text: 'Đoạn dễ bị hỏi nhất. Ở nhịp trước, `_latest` đã tự đoán thêm vài bước. Giờ nó bỏ phần đoán, **lùi về** bản chụp cuối cùng server gửi. Sau đó nó đoán lại từ các thao tác còn chờ.', notes: [
        { line: 182, has: '_latest.restore', t: 'Dòng này chạy 60 lần mỗi giây, còn bản mới chỉ tới 20 lần. Vậy một bản chụp được dùng lại nhiều lần.' },
        { line: 190, has: 'own.write(buffer)', t: '`MatchClient` cầm `buffer` nhưng không đọc byte nào. `AthleteState` tự ghi, rồi `AthleteState` tự đọc.' } ] },
    ],
    benefits: [
      'Tầng mạng chỉ chuyển một dãy byte. Thêm một giá trị vào `AthleteState` thì `MatchClient` và `ServerMatch` không phải sửa.',
      'Một cơ chế dùng cho ba nhu cầu: đang chơi, vào xem giữa trận, rớt mạng quay lại. Cả ba đều nhận trọn trạng thái.',
      'Kiểm thử dễ: bài test khôi phục sang `MatchSim` khác, chơi tiếp cùng thao tác và so từng byte.',
    ],
    without: 'Tầng mạng phải tự liệt kê từng giá trị để gửi, rồi client gán lại từng giá trị. Quên một giá trị thì hai máy lệch nhau mà không báo lỗi. Bóng đá trong repo gần với cách này: class ngoài `FootballSnapshot` đọc từng thuộc tính của trận, nên thêm thuộc tính là phải sửa cả ở đó.',
    withoutCode: `# Phác họa, KHÔNG có trong game
func _send_state():
	send(sim.tick, sim.holder, sim.ball.position, sim.ball.velocity,
		sim.athletes[0].pos, sim.athletes[0].z, sim.athletes[1].pos)
	# … còn hàng chục giá trị nữa, và tầng mạng phải biết hết

func on_state(tick, holder, ball_pos, ball_vel, pos_0, z_0, pos_1):
	sim.tick = tick
	sim.holder = holder     # quên một dòng là lệch, không báo lỗi`,
    limits: [
      'Thứ tự và kích thước phải khớp giữa ghi và đọc. Không có gì kiểm tra lúc chạy, chỉ có test bắt được.',
      'Tính “kín” là quy ước: GDScript không có `private`, các thuộc tính được lưu đều công khai và `_show()` còn sửa thẳng `pos`, `z` của `sim` sau khi khôi phục.',
      'Bản lưu không chứa mọi thứ: `params`, `team_size` phải giống sẵn ở hai máy, còn `_history` (32 nhịp dùng cho bù trễ và cho máy chơi) không được ghi.',
      'Không phải Undo cho người chơi, và bản lưu được tạo ở một `MatchSim`, khôi phục ở `MatchSim` khác.',
    ],
    drift: [
      { t: 'Tài liệu thiết kế của repo ghi Memento “Not used”. Dòng này nói về **lưu và tải game cục bộ**: quyết định PD-008 và PD-019 từng chọn Memento cho file save, sau bị PD-048 thay thế vì dữ liệu chuyển lên server. Báo cáo nói về trạng thái trận đấu qua mạng. Hai câu nói về hai chuyện khác nhau.', s: 'docs' },
      { t: 'PD-055, quyết định về mạng của trận bóng rổ, dùng từ “snapshots” nhưng cột pattern ghi Strategy (nguồn điều khiển), không ghi Memento. Tên Memento là do nhóm đối chiếu code với cấu trúc GoF khi viết báo cáo.' },
      { t: 'Báo cáo nói `_show()` khôi phục “bản cũ hơn”. Đúng nhưng thiếu: code khôi phục **hai** bản liền nhau, vào `sim` và `_next`, rồi nội suy giữa hai bản. Tính cả `_latest`, mỗi nhịp có tối đa ba lần khôi phục.', s: 'view' },
      { t: 'Báo cáo nói cầu lông, bida, bóng bàn cũng có cặp `snapshot()`/`restore()`: đúng, nhưng bóng bàn trả về `Array` chứ không phải dãy byte. Bóng đá không theo cách này mà dùng class ngoài `FootballSnapshot`.', s: 'football' },
      { t: 'Hai hàm `snapshot()`, `restore()` và toàn bộ `MatchClient` không đổi so với commit của báo cáo, số dòng báo cáo trích (181–187) vẫn đúng. Con số 209 byte cũng khớp khi cộng các lệnh ghi.', s: 'snap' },
    ],
    recall: [
      ['Trong trận bóng rổ trực tuyến, ai tự chụp, ai giữ bản chụp?', '`MatchSim` là trận đấu, tự chụp và tự đọc lại. `MatchClient` ở máy người chơi chỉ giữ, tối đa 12 bản.'],
      ['Vì sao báo cáo chỉ ghi là biến thể?', 'Bản chụp là dãy byte, không có class riêng. Chụp ở server nhưng dựng lại ở máy người chơi. Mục đích là đồng bộ mạng, không phải hoàn tác.'],
    ],
    cite: [{ rp: '7.2.6', note: 'Memento (biến thể) trong đồ án' }, { rp: '7.3.1', note: 'bảng mức độ: Biến thể' }, { s: 'snap' }, { s: 'rest' }, { s: 'own' }, { s: 'athRead' }, { s: 'drill' }, { s: 'test' }],
  },

  quiz: [
    { id: 'mem-q12', stage: 1, level: 1, core: true, q: 'Tình huống nào nên nghĩ tới Memento?', options: [
      { t: 'Quán có nhiều cách tính tiền, mỗi khung giờ dùng một cách khác nhau', why: 'Một việc có nhiều cách làm thì nghĩ tới Strategy.' },
      { t: 'Đang sửa mẫu áo lớp, cần quay về đúng như trước khi sửa', ok: true, why: 'Đúng: cất sẵn tình trạng lúc trước thì quay về được, không cần nhớ đã sửa những gì.' },
      { t: 'Lớp trưởng đăng tin thì mọi người theo dõi đều phải được báo', why: 'Một bên thay đổi, nhiều bên cần được báo: đó là Observer.' },
      { t: 'Nút của tai nghe phản ứng khác nhau khi đang phát và khi đang dừng', why: 'Phản ứng tùy theo trạng thái hiện tại: đó là State. Không có gì được cất lại để quay về.' } ] },
    { id: 'mem-q2', stage: 1, level: 1, core: true, q: 'Việc nào Caretaker KHÔNG được làm?', options: [
      { t: 'Quyết định lúc nào cần chụp', why: 'Được. Nơi giữ có thể yêu cầu chụp, miễn là không tự chụp lấy.' },
      { t: 'Bỏ bớt các bản chụp quá cũ', why: 'Được. Giữ mấy bản, bỏ bản nào là việc của nơi giữ.' },
      { t: 'Đưa một bản chụp lại cho Originator', why: 'Được. Giống Nam đưa hộp lại cho bạn.' },
      { t: 'Mở bản chụp ra sửa một giá trị', ok: true, why: 'Đúng: chỉ Originator được ghi và đọc nội dung. Caretaker chỉ cất giữ.' } ] },
    { id: 'mem-q3', stage: 1, level: 2, core: true, q: 'Cùng làm Hoàn tác, Command và Memento khác nhau ở đâu?', options: [
      { t: 'Command lưu việc đã làm, Memento lưu trạng thái lúc chưa làm', ok: true, why: 'Đúng: lệnh tự trả lại việc nó đã làm, còn Memento trả lại cả trạng thái đã chụp.' },
      { t: 'Command hoàn tác một bước, Memento hoàn tác được nhiều bước', why: 'Cả hai đều làm được nhiều bước nếu giữ một ngăn xếp.' },
      { t: 'Command chỉ dùng cho giao diện, Memento chỉ dùng cho dữ liệu', why: 'Cả hai không bị giới hạn ở loại ứng dụng nào.' },
      { t: 'Command cần nhiều bộ nhớ hơn Memento vì phải lưu cả đối tượng', why: 'Thường ngược lại: Memento chép trạng thái nên tốn bộ nhớ hơn.' } ] },
    { id: 'mem-q5', stage: 2, level: 1, core: true, q: 'Trong trận bóng rổ trực tuyến, Originator và Caretaker lần lượt là gì?', options: [
      { t: '`ServerMatch` và `MatchSim`', why: '`ServerMatch` chỉ yêu cầu chụp; `MatchSim` là Originator chứ không phải Caretaker.' },
      { t: '`MatchSim` và `MatchClient`', ok: true, why: 'Đúng: `MatchSim` tự ghi và tự đọc, `MatchClient` giữ các bản trong `_snapshots`.' },
      { t: '`MatchClient` và `ServerMatch`', why: '`MatchClient` là bên giữ. Server không giữ lại bản nào sau khi gửi.' },
      { t: '`MatchClient` và `MatchSim`', why: 'Bị đảo vai. `MatchSim` mới là bên tự chụp, `MatchClient` là bên giữ.' } ] },
    { id: 'mem-q11', stage: 2, level: 1, core: true, q: 'Vì sao trận bóng rổ trực tuyến hợp với Memento?', options: [
      { t: 'Vì người chơi cần hoàn tác cú ném vừa rồi nếu bóng không vào rổ', why: 'Game không cho hoàn tác. Bản chụp dùng để các máy thấy cùng một trận.' },
      { t: 'Vì một trận có nhiều cách chấm điểm, và server phải chọn một cách', why: 'Chọn cách chấm điểm là việc của Strategy.' },
      { t: 'Vì phải chuyển cả trận sang máy khác mà nơi gửi không cần biết từng giá trị', ok: true, why: 'Đúng: trận đấu tự chụp mình thành một bản, phần gửi và cất chỉ chuyển bản đó đi.' },
      { t: 'Vì tiến trình của người chơi phải được cất thành file trên máy của họ', why: 'Game không lưu tiến trình trên máy người chơi. Dữ liệu tài khoản nằm ở server.' } ] },
    { id: 'mem-q6', stage: 2, level: 2, s: 'rest', q: 'Ai đó đổi chỗ hai dòng đọc `holder` và `shooter` trong `restore()`, giữ nguyên `snapshot()`. Chuyện gì xảy ra?', options: [
      { t: 'Game báo lỗi ngay vì tên thuộc tính trong dãy byte không khớp', why: 'Dãy byte không chứa tên thuộc tính, chỉ có thứ tự.' },
      { t: 'Mọi giá trị phía sau đều bị lệch và đọc ra số vô nghĩa', why: 'Hai giá trị cùng dài 1 byte (`get_8`) nên phần sau không bị lệch.' },
      { t: 'Không sao, vì `restore()` tự tìm đúng thuộc tính để gán', why: 'Không có cơ chế tìm. `StreamPeerBuffer` đọc tuần tự.' },
      { t: 'Client hiểu nhầm người cầm bóng mà không có lỗi nào hiện ra', ok: true, why: 'Đúng: hai giá trị bị tráo âm thầm. Đây là cái giá của việc phải giữ khớp thứ tự.' } ] },
    { id: 'mem-q7', stage: 2, level: 2, s: 'keep', q: 'Đọc đoạn code. `MatchClient` dựa vào đâu để biết một bản lưu đã cũ?', options: [
      { t: 'Biến `tick` được gửi kèm bên ngoài dãy byte', ok: true, why: 'Đúng: đó là nhãn ngoài hộp. Caretaker không phải giải mã `bytes`.' },
      { t: 'Bốn byte đầu của `bytes`, nơi `snapshot()` ghi `tick`', why: 'Đúng là `tick` cũng nằm ở đó, nhưng đoạn code này không đọc vào trong.' },
      { t: 'Kích thước của `bytes` so với bản liền trước', why: 'Không có dòng nào so kích thước.' },
      { t: 'Giá trị `ack_seq` nhỏ hơn `_acked`', why: '`ack_seq` chỉ dùng để đo độ trễ ở đây, không quyết định bỏ bản nào.' } ] },
    { id: 'mem-q8', stage: 2, level: 2, s: 'own', q: 'Vì sao phải gọi `_latest.restore(…)` ở mỗi nhịp, kể cả khi chưa có bản mới?', options: [
      { t: 'Vì `_snapshots` tự xóa bản lưu sau khi được dùng', why: 'Khôi phục không xóa bản lưu; nó chỉ bị bỏ khi quá 12 bản hoặc trùng nhịp.' },
      { t: 'Vì server yêu cầu client xác nhận lại ở mỗi nhịp', why: 'Đoạn này chạy hoàn toàn ở client, không gửi gì.' },
      { t: 'Vì `predict()` của nhịp trước đã làm `_latest` thay đổi', ok: true, why: 'Đúng: phải lùi về trạng thái đã xác nhận rồi dự đoán lại, nếu không các thao tác bị cộng dồn hai lần.' },
      { t: 'Vì hai vận động viên dùng chung một đối tượng `_latest`', why: 'Dùng chung một `MatchSim` không phải lý do; mỗi người có `AthleteState` riêng.' } ] },
    { id: 'mem-q9', stage: 2, level: 3, s: 'football', q: 'Bóng đá đưa trận đấu thành byte bằng `FootballSnapshot`. Vì sao nó xa Memento hơn `MatchSim`?', options: [
      { t: 'Vì nó dùng `var_to_bytes` thay cho `StreamPeerBuffer`', why: 'Công cụ mã hóa không quyết định pattern.' },
      { t: 'Vì một class bên ngoài đọc từng thuộc tính, trận đấu không tự chụp', ok: true, why: 'Đúng: Memento yêu cầu chính Originator tạo và đọc bản lưu.' },
      { t: 'Vì nó gửi qua mạng, còn Memento chỉ được lưu trong bộ nhớ', why: 'Bóng rổ cũng gửi qua mạng. Nơi lưu không phải điểm phân biệt.' },
      { t: 'Vì nó gửi thêm danh sách `events` cùng với trạng thái', why: 'Gửi kèm dữ liệu khác không làm mất hay tạo ra Memento.' } ] },
    { id: 'mem-q10', stage: 2, level: 3, s: 'docs', q: 'Dòng tài liệu này có mâu thuẫn với mục 7.2.6 của báo cáo không?', options: [
      { t: 'Có, nên báo cáo sai và phải bỏ Memento khỏi danh sách', why: 'Phải đọc hết dòng: phạm vi của nó là file save cục bộ.' },
      { t: 'Có, vì `snapshot()` được viết sau khi tài liệu này ra đời', why: 'Không có căn cứ. Lý do là hai câu nói về hai tính năng khác nhau.' },
      { t: 'Không, vì tài liệu thiết kế viết sai và nên được bỏ qua', why: 'Tài liệu đúng trong phạm vi của nó: game không có file save cục bộ.' },
      { t: 'Không, vì dòng này nói về lưu game cục bộ, không về trận trực tuyến', ok: true, why: 'Đúng: “There is no local save”. Báo cáo nói về ảnh chụp trận đấu qua mạng và ghi rõ là biến thể.' } ] },
  ],

  cards: [
    { id: 'mem-c1', stage: 1, f: 'Memento giải quyết bài toán gì?', b: 'Cất tình trạng của một object để sau này quay về như cũ. Phần bên trong vẫn được giấu kín, gọi là đóng gói.' },
    { id: 'mem-c2', stage: 1, f: 'Ba vai trò của Memento, mỗi vai được làm gì?', b: '**Originator**: tự chụp, tự đọc lại. **Memento**: là bản chụp. **Caretaker**: chỉ giữ và đưa lại, không mở ra.' },
    { id: 'mem-c9', stage: 1, f: 'Vì sao để object tự chụp, không nhờ nơi khác chép giúp?', b: 'Object biết rõ nhất mình có gì. Nơi khác chép thì dễ thiếu, và object thêm thuộc tính là nơi đó phải sửa theo.' },
    { id: 'mem-c3', stage: 1, f: 'Cùng để hoàn tác, Memento khác Command ở đâu?', b: 'Memento cất **tình trạng** lúc trước. Command nhớ **việc đã làm** rồi làm ngược lại, có khi kèm một số cũ. Việc không làm ngược được, như làm mờ ảnh, thì chọn Memento.' },
    { id: 'mem-c5', stage: 2, f: 'Memento nằm ở đâu trong game?', b: 'Trận bóng rổ trực tuyến. `MatchSim` tự chụp (Originator). Bản chụp là dãy byte (Memento). `MatchClient` ở máy người chơi giữ các bản đó (Caretaker).' },
    { id: 'mem-c10', stage: 2, f: 'Không dùng Memento cho trận bóng rổ trực tuyến thì sao?', b: 'Phần gửi nhận phải tự kể ra hàng chục giá trị của trận. Quên một cái là hai máy lệch nhau mà không báo lỗi.' },
    { id: 'mem-c6', stage: 2, f: 'Vì sao báo cáo chỉ ghi Memento là biến thể?', b: 'Bản chụp là dãy byte, không có class riêng. Chụp ở server, dựng lại ở máy người chơi. Dùng để đồng bộ mạng, không phải hoàn tác.' },
    { id: 'mem-c8', stage: 2, f: 'Tài liệu nhóm ghi “không dùng Memento” vì game không lưu tiến trình trên máy. Trả lời sao?', b: 'Hai chuyện khác nhau. Tài liệu nói về file lưu tiến trình trên máy. Báo cáo nói về bản chụp trận đấu gửi qua mạng, và ghi là biến thể.' },
  ],

  viva: [
    { id: 'mem-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Memento: giải quyết vấn đề gì, gồm những vai trò nào?',
      points: [
        { id: 'prob', label: 'Lưu trạng thái để khôi phục về sau', w: 3, any: ['khôi phục', 'phục hồi', 'quay lại trạng thái', 'quay về trạng thái', 'trở lại trạng thái', 'trở về trạng thái', 'trạng thái trước đó', 'tình trạng trước', 'về lúc trước', 'như lúc trước', 'lưu tình trạng', 'cất tình trạng', 'undo', 'hoàn tác', 'restore', 'quay về được', 'quay lại được', 'trở lại', 'quay về', 'quay lại', 'lùi về', 'ctrl z', 'nạp lại', 'trở về', 'lưu trạng thái', 'lưu lại trạng thái', 'lưu state', 'lưu lại state', 'sao lưu', 'backup', 'như cũ', 'như trước', 'như ban đầu', 'lưu lại tình trạng', 'ghi lại tình trạng', 'giữ lại tình trạng', 'chép lại tình trạng'], hint: 'Dán thử chiếc mũ thấy xấu thì bạn muốn gì?' },
        { id: 'orig', label: 'Originator tự tạo và tự đọc bản lưu', w: 3, any: ['tự chụp', 'object tự', 'object gốc', 'đối tượng tự', 'tự chép mình', 'tự chép lại mình', 'tự mở hộp', 'ảnh tự', 'tự lưu', 'tự ghi', 'tự tạo', 'tự đóng gói', 'tự khôi phục', 'chính đối tượng', 'chính nó', 'originator tự', 'originator tạo', 'originator chụp', 'originator là', 'originator sẽ', 'originator lưu', 'tự xuất', 'tự nạp', 'tự đọc', 'gốc tự', 'tự nó', 'bản thân đối tượng', 'đối tượng đó tự', 'object đó tự', 'originator + tạo ra', 'gốc tạo', 'gốc sẽ tự', 'gốc là người tạo'], hint: 'Ai là người chụp trạng thái?' },
        { id: 'care', label: 'Caretaker chỉ giữ, không đọc nội dung', w: 2, any: ['không đọc', 'không mở', 'không xem', 'không biết bên trong', 'chỉ giữ', 'giữ hộ', 'người giữ', 'nơi giữ', 'caretaker chỉ', 'caretaker giữ', 'caretaker cất', 'caretaker là', 'caretaker lưu', 'caretaker cầm', 'caretaker không', 'chỉ cất', 'không đụng vào', 'không đụng tới', 'không được mở', 'không được đọc', 'chỗ cất', 'chỗ giữ', 'nơi cất', 'cầm hộ', 'chỉ lưu', 'cất giữ', 'chỉ cầm', 'không được xem', 'không biết nội dung', 'không can thiệp', 'không tò mò'], hint: 'Bản lưu được giao cho ai, và người đó được làm gì?' },
        { id: 'enc', label: 'Không phá vỡ đóng gói', w: 2, any: ['đóng gói', 'giấu kín', 'được giấu', 'vẫn giấu', 'bị giấu', 'không đụng được', 'không đụng vào được', 'không ai đụng', 'encapsulation', 'không làm lộ', 'che giấu', 'không để lộ', 'không cần public', 'giữ kín', 'private', 'phơi ra', 'riêng tư', 'không phải public', 'không phải mở public', 'không lộ ra', 'không bị lộ', 'không phải phơi', 'không lộ dữ liệu', 'không để class khác', 'bên ngoài không thấy', 'bên ngoài không biết', 'nội bộ', 'không phá đóng', 'giấu đi', 'giấu bên trong'], hint: 'Vì sao không để class khác chép từng thuộc tính cho nhanh?' },
      ],
      wrong: [{ any: ['caretaker đọc rồi', 'caretaker được đọc', 'caretaker tự đọc', 'caretaker tự chép', 'caretaker tự chụp', 'caretaker chụp trạng thái', 'caretaker đọc trạng thái rồi', 'caretaker sẽ đọc', 'caretaker sẽ chụp', 'caretaker sẽ tự chép', 'caretaker sẽ tự chụp', 'caretaker thì tự chụp', 'caretaker thì chụp', 'caretaker là người chụp', 'caretaker đi đọc'], fix: 'Caretaker chỉ **giữ** và trả lại. Việc chụp và đọc là của Originator.' }, { any: ['originator chỉ giữ', 'originator chỉ cất', 'originator thì giữ', 'originator thì chỉ giữ', 'originator giữ hộ', 'originator giữ giùm', 'originator là người giữ', 'originator là nơi giữ', 'originator là nơi cất', 'originator không mở'], fix: 'Originator là object gốc, tự chụp và tự đọc lại. Người giữ là Caretaker.' }],
      model: 'Memento dùng khi cần đưa một object quay về như lúc trước, ví dụ nút Hoàn tác, mà vẫn giữ đóng gói. Có ba vai trò. Originator là object gốc, nó tự chụp trạng thái của mình và cũng tự đọc lại. Memento là bản chụp. Caretaker là nơi giữ bản chụp, khi cần thì đưa lại, nhưng không mở ra xem. Nhờ vậy các thuộc tính vẫn để private. Object có thêm thuộc tính mới thì chỉ sửa ở chính nó.',
      memo: 'Tự chụp, nhờ giữ, tự mở.',
      follow: [
        { miss: 'enc', q: 'Tôi cứ để mọi thuộc tính public rồi class lịch sử tự chép, chạy vẫn đúng. Sao phải bày ra Memento?', points: [
          { id: 'dep', label: 'Class lưu phụ thuộc vào từng thuộc tính, thêm thuộc tính phải sửa theo', w: 6, any: ['phụ thuộc', 'sửa theo', 'phải sửa', 'sửa cả', 'sửa hai nơi', 'thêm trường', 'thêm thuộc tính', 'quên', 'biết hết', 'coupling', 'dính chặt', 'dính nhau', 'dính vào', 'đổi bên này', 'hỏng theo', 'đổi theo', 'liệt kê', 'phải nhớ', 'phải biết', 'từng thuộc tính', 'từng trường', 'thêm field', 'thêm biến', 'bảo trì'], hint: 'Khi đối tượng có thêm một thuộc tính thì ai phải sửa?' },
          { id: 'open', label: 'Ai cũng gán được giá trị sai, mất đóng gói', w: 4, any: ['đóng gói', 'gán bậy', 'gán sai', 'ai cũng', 'bên ngoài sửa', 'encapsulation', 'không kiểm soát', 'giá trị vô lý', 'bị lộ', 'lộ ra', 'lộ hết', 'cũng sửa được', 'cũng ghi', 'chỗ nào cũng', 'class nào cũng', 'sửa bậy', 'tùy tiện', 'tự bảo vệ', 'cũng gán được', 'không ai cản', 'không cản được', 'không hợp lệ', 'sửa bừa', 'quyền kiểm soát', 'ai muốn', 'tự ý', 'lung tung', 'nơi khác sửa', 'class khác sửa', 'code khác'], hint: 'Thuộc tính public thì ai ghi vào được?' } ],
          model: 'Vì class lịch sử sẽ phụ thuộc vào từng thuộc tính: đối tượng thêm một thuộc tính là phải sửa cả hai nơi, quên thì hoàn tác thiếu. Ngoài ra thuộc tính public thì ai cũng gán được giá trị sai, mất đóng gói.' },
        { q: 'Nhược điểm lớn nhất của Memento là gì, và em xử lý thế nào?', points: [
          { id: 'cost', label: 'Tốn bộ nhớ và thời gian khi trạng thái lớn hoặc chụp dày', w: 6, any: ['bộ nhớ', 'memory', 'tốn thời gian', 'tốn ram', 'dung lượng', 'nặng hơn', 'rất nặng', 'quá nặng', 'bị nặng', 'sẽ nặng', 'nặng máy', 'làm chậm', 'chậm hơn', 'chậm đi', 'bị chậm', 'chạy chậm', 'tốn bộ', 'ram', 'tốn chỗ', 'chiếm nhiều', 'phình', 'copy nhiều', 'tốn kém', 'tốn nhiều'], hint: 'Mỗi bản lưu là một bản sao của cái gì?' },
          { id: 'fix', label: 'Giới hạn số bản, chỉ lưu phần thay đổi hoặc dùng Command', w: 4, any: ['giới hạn', 'bỏ bản cũ', 'bỏ bớt', 'xóa bản cũ', 'phần thay đổi', 'tối đa', 'số bản', 'dùng command', 'sang command', 'bằng command', 'bản gần nhất', 'cũ quá', 'chỉ giữ', 'đặt trần', 'phần khác', 'quá thì bỏ', 'quá thì xóa', 'xóa bớt', 'xóa cái cũ', 'bỏ cái cũ', 'chỉ lưu', 'chỉ ghi', 'chênh lệch', 'mấy bản', 'vài bản', 'bản cũ nhất', '12 bản', 'mười hai bản', 'ít lần hơn', 'lưu ít'], hint: 'Làm sao để số bản lưu không tăng mãi?' } ],
          model: 'Mỗi bản lưu là một bản sao trạng thái, nên trạng thái lớn hoặc chụp dày sẽ tốn bộ nhớ và thời gian. Em giới hạn số bản, bỏ bản cũ nhất, hoặc chỉ lưu phần thay đổi.' },
      ] },
    { id: 'mem-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Memento cho trận bóng rổ trực tuyến? Nếu không dùng thì sao?',
      points: [
        { id: 'need', label: 'Máy người chơi phải dựng lại trọn trận đấu đang chạy ở server', w: 3, any: ['cả trận', 'trọn trận', 'toàn bộ trận', 'nguyên trận', 'trận đấu đầy đủ', 'toàn bộ trạng thái', 'trọn trạng thái', 'cả trạng thái', 'tình trạng trận', 'trạng thái trận', 'hàng chục giá trị', 'rất nhiều giá trị', 'dựng lại', 'đồng bộ', 'cùng một trận', 'thấy giống nhau', 'thấy như nhau', 'hai máy giống', 'hai máy phải khớp', 'chạy ở server', 'chạy trên server', 'đủ thông tin', 'vẽ lại', 'trận chính', 'thông tin để vẽ', 'hai máy cùng thấy', 'gửi trạng thái', 'chuyển trạng thái'], hint: 'Trận thật chạy ở server. Máy người chơi cần có gì để vẽ ra được?' },
        { id: 'bad', label: 'Không dùng: phần gửi nhận phải kể từng giá trị, quên một cái là hai máy lệch', w: 4, any: ['từng giá trị', 'từng cái', 'từng thuộc tính', 'từng biến', 'từng thông số', 'từng thứ', 'từng số', 'gửi lẻ', 'liệt kê', 'kể ra', 'quên một', 'quên mất', 'bị quên', 'dễ quên', 'bị sót', 'dễ sót', 'sót một', 'sót cái', 'thiếu cái', 'mỗi bên một kiểu', 'bên này một kiểu', 'gửi thiếu', 'bị thiếu', 'dễ thiếu', 'thiếu một', 'phải biết hết', 'phải nhớ hết', 'lệch nhau', 'bị lệch', 'lệch với', 'không khớp', 'mỗi máy một kiểu', 'khác nhau giữa hai máy', 'không báo lỗi'], hint: 'Thử tự gửi tỉ số, đồng hồ, vị trí bóng… rồi quên mất một thứ.' },
        { id: 'good', label: 'Dùng rồi: trận đấu tự chụp, phần gửi và cất không cần biết bên trong', w: 3, any: ['tự chụp', 'tự ghi', 'tự gói', 'tự đóng gói', 'tự đọc', 'tự lưu', 'tự khôi phục', 'chỉ giữ', 'chỉ chuyển', 'chỉ gửi', 'chỉ cất', 'không cần biết', 'không phải biết', 'không biết bên trong', 'không mở', 'giữ nguyên', 'không phải sửa', 'không cần sửa', 'khỏi sửa', 'chỉ sửa một chỗ', 'chỉ sửa ở', 'một bản chụp', 'một gói', 'gói lại thành'], hint: 'Ai chụp trận đấu? Phần gửi có cần biết trong bản chụp có gì không?' },
      ],
      wrong: [{ any: ['để người chơi hoàn tác', 'cho người chơi hoàn tác', 'để người chơi undo', 'cho người chơi undo', 'để hoàn tác cú ném', 'để undo cú ném'], fix: 'Người chơi không hoàn tác được gì trong trận. Bản chụp ở đây để **các máy thấy cùng một trận**.' }],
      model: 'Trận bóng rổ thật chạy ở server, còn máy người chơi phải dựng lại cả trận để vẽ. Trận có hàng chục giá trị như tỉ số, đồng hồ, vị trí bóng. Nếu không dùng Memento, phần gửi nhận phải kể ra từng giá trị rồi gán lại từng cái. Quên một cái là hai máy lệch nhau mà không báo lỗi. Với Memento, trận đấu tự chụp mình thành một bản. Phần gửi và cất chỉ chuyển bản đó đi, nên trận có thêm giá trị thì hai phần này không phải sửa.',
      memo: 'Trận tự gói mình, người chuyển không cần mở.',
      follow: [
        { miss: 'bad', q: 'Vậy cứ gửi từng giá trị: tỉ số, đồng hồ, vị trí bóng. Có gì không ổn?', points: [
          { id: 'miss', label: 'Nhiều giá trị nên dễ quên, thêm giá trị là phải sửa phần gửi nhận', w: 10, any: ['quên', 'sót', 'thiếu', 'lệch', 'không khớp', 'không báo lỗi', 'phải sửa', 'sửa theo', 'sửa cả', 'nhiều quá', 'quá nhiều', 'hàng chục', 'khó quản lý', 'dễ sai', 'phải biết', 'phụ thuộc'], hint: 'Trận có hàng chục giá trị, và sau này còn thêm nữa.' } ],
          model: 'Trận có hàng chục giá trị nên rất dễ quên một cái, và hai máy lệch nhau mà không báo lỗi. Mỗi lần trận có thêm giá trị, em lại phải sửa cả phần gửi lẫn phần nhận.' },
        { q: 'Dùng Memento ở đây có điểm yếu gì?', points: [
          { id: 'lim', label: 'Đọc phải đúng thứ tự đã ghi, sai thì không báo lỗi; hoặc chỉ là biến thể', w: 10, any: ['thứ tự', 'trình tự', 'đọc sai', 'số sai', 'không báo lỗi', 'không ai báo', 'âm thầm', 'biến thể', 'không có class', 'không có lớp', 'không phải hoàn tác', 'không để hoàn tác', 'không phải undo', 'quy ước', 'tốn bộ nhớ', 'tốn dung lượng'], hint: 'Bản chụp là một dãy số. Đọc nhầm thứ tự thì sao?' } ],
          model: 'Bản chụp là dãy byte nên lúc đọc phải đúng thứ tự đã ghi. Đọc sai thì ra số sai mà không báo lỗi. Ngoài ra đây chỉ là biến thể, vì không có class Memento riêng.' },
      ] },
    { id: 'mem-v2', level: 'co-ban', kind: 'khac', q: 'Memento khác Command ở chỗ nào? Cả hai đều dùng để hoàn tác (Undo), vậy khi nào em chọn cái nào?',
      points: [
        { id: 'cmd', label: 'Command: lưu thao tác, lệnh tự làm ngược hoặc trả lại số cũ đã nhớ', w: 4, any: ['command lưu lại việc', 'command cất việc', 'command + đã làm gì', 'thao tác ngược', 'phép ngược', 'lệnh ngược', 'làm ngược', 'làm ngược lại', 'chạy ngược', 'việc đã làm', 'command lưu thao tác', 'command lưu lại thao tác', 'command lưu việc', 'command lưu hành động', 'command thì lưu thao tác', 'command nhớ', 'command thì nhớ', 'command ghi', 'phép đảo', 'thao tác đảo', 'đảo lại', 'nhớ việc', 'nhớ thao tác', 'lệnh đảo', 'đảo ngược', 'lệnh undo', 'trừ lại', 'hành động ngược', 'command + ngược', 'ghi lại việc', 'lưu lệnh', 'lưu hành động', 'command + hành động', 'command + thao tác', 'là thao tác', 'từng thao tác', 'ghi một việc', 'ghi từng việc', 'sổ chi tiêu', 'tờ phiếu', 'đặt lại số cũ', 'trừ 5', 'command + đã làm'], hint: 'Command ghi nhớ điều gì, và đi lùi bằng cách nào?' },
        { id: 'mem', label: 'Memento: lưu trạng thái, hoàn tác bằng cách trả lại ảnh chụp', w: 4, any: ['ảnh chụp', 'bản chụp', 'tình trạng lúc', 'tình trạng trước', 'tình trạng cũ', 'lưu tình trạng', 'cất tình trạng', 'nhớ tình trạng', 'memento + tình trạng', 'memento cất', 'memento lưu trạng thái', 'memento lưu lại trạng thái', 'memento thì lưu trạng thái', 'memento nhớ', 'memento ghi', 'memento chụp', 'trạng thái trước', 'chụp trạng thái', 'chụp lại trạng thái', 'khôi phục trạng thái', 'trả lại trạng thái', 'bản lưu', 'snapshot', 'bản sao trạng thái', 'nguyên trạng thái', 'toàn bộ trạng thái', 'toàn bộ state', 'nạp lại state', 'nạp lại trạng thái', 'chụp + state', 'chụp + trạng thái', 'trạng thái ban đầu', 'memento + ảnh', 'memento + toàn bộ', 'memento + bản sao', 'memento + trạng thái lúc', 'copy trạng thái', 'bản copy', 'lưu lại state', 'lưu state', 'memento + lưu state', 'cái hộp', 'bản đã chụp', 'giữ tình trạng', 'là tình trạng', 'memento + trạng thái cũ'], hint: 'Memento ghi nhớ điều gì?' },
        { id: 'when', label: 'Chọn theo việc có thao tác ngược hay không và chi phí bộ nhớ', w: 2, any: ['không có thao tác ngược', 'không đảo ngược được', 'không thể đảo ngược', 'không có phép ngược', 'khó đảo ngược', 'bộ nhớ', 'nhẹ hơn', 'phức tạp', 'kết hợp', 'phối hợp', 'không làm ngược được', 'không ngược được', 'không đảo được', 'khó đảo', 'khó làm ngược', 'dùng cả hai', 'tùy thao tác', 'ít tốn', 'tốn hơn', 'tốn ram', 'tốn nhiều', 'đỡ tốn', 'không có cách ngược', 'khó viết ngược', 'không tính ngược', 'dễ viết', 'dễ đảo', 'trạng thái nhỏ', 'trạng thái lớn', 'khó undo', 'ram', 'làm mờ', 'dễ làm ngược', 'dễ ngược', 'cho nhẹ'], hint: 'Làm mờ một bức ảnh thì chạy ngược thế nào?' },
      ],
      swap: 'Bạn đang nói ngược. Memento cất **tình trạng lúc trước** và trả lại bản chụp đó. Command nhớ **việc đã làm** rồi làm ngược lại, có khi kèm vài số cũ.',
      sides: [
        { name: ['memento', 'momento'], says: ['cất tình trạng', 'lưu tình trạng', 'lưu lại tình trạng', 'nhớ tình trạng', 'giữ tình trạng', 'ghi tình trạng', 'chụp tình trạng', 'chụp lại tình trạng', 'tình trạng lúc trước', 'tình trạng trước', 'tình trạng cũ', 'lưu trạng thái', 'lưu lại trạng thái', 'cất trạng thái', 'nhớ trạng thái', 'chụp trạng thái', 'chụp lại trạng thái', 'trạng thái cũ', 'trạng thái trước', 'trạng thái lúc trước', 'bản chụp', 'bản đã chụp', 'ảnh chụp', 'chụp lại', 'chụp toàn bộ', 'chụp cả', 'snapshot', 'cái hộp', 'hộp kín', 'trong hộp', 'mở hộp', 'giữ nguyên tấm ảnh', 'tốn bộ nhớ', 'tốn ram', 'originator', 'caretaker'] },
        { name: ['command', 'comand'], says: ['việc đã làm', 'nhớ + đã làm gì', 'ghi + đã làm gì', 'lưu + đã làm gì', 'nhớ việc', 'ghi việc', 'ghi lại việc', 'ghi một việc', 'ghi từng việc', 'lưu việc', 'lưu thao tác', 'lưu lại thao tác', 'nhớ thao tác', 'ghi thao tác', 'ghi lại thao tác', 'từng thao tác', 'lưu hành động', 'nhớ hành động', 'ghi hành động', 'ghi lại hành động', 'lưu lệnh', 'làm ngược lại', 'làm ngược việc', 'thì làm ngược', 'rồi làm ngược', 'để làm ngược', 'trừ lại', 'sổ chi tiêu', 'tờ phiếu', 'kèm số cũ', 'nhẹ hơn', 'đỡ tốn', 'ít tốn', 'execute', 'invoker'] },
      ],
      model: 'Hai pattern khác nhau ở thứ được cất. Memento cất tình trạng của object lúc trước, muốn hoàn tác thì trả lại bản chụp đó. Command nhớ việc đã làm, muốn hoàn tác thì làm ngược việc đó, hoặc đặt lại vài số cũ mà lệnh đã ghi. Em chọn Command khi việc dễ làm ngược, ví dụ cộng 5 thì trừ 5, vì nó nhẹ. Em chọn Memento khi không làm ngược được, ví dụ làm mờ ảnh, và chấp nhận tốn bộ nhớ hơn. Hai pattern cũng dùng chung được: lệnh giữ một bản chụp trước khi chạy.',
      memo: 'Memento nhớ đang thế nào, Command nhớ đã làm gì.',
      follow: [
        { q: 'Trong game của em có chỗ nào trạng thái và thao tác phối hợp với nhau không?', points: [
          { id: 'st', label: 'Khôi phục trạng thái mới nhất của server', w: 5, any: ['restore', 'khôi phục', 'bản mới nhất', 'snapshot', '_latest', 'ảnh chụp', 'trạng thái server', 'phục hồi', 'nạp lại', 'bản lưu mới nhất', 'trạng thái + server gửi', 'bản chụp', 'bản server', 'trạng thái chuẩn', 'dựng lại'], hint: 'Máy bạn đoán trước, rồi bản chụp của server tới. Nó làm gì đầu tiên?' },
          { id: 'cmd', label: 'Chạy lại các Intent chưa được xác nhận', w: 5, any: ['intent', 'chạy lại', 'predict', '_pending', 'thao tác chưa', 'dự đoán', 'replay', 'đoán lại', 'intent + chạy tiếp', 'thao tác + chạy tiếp', 'server chưa', 'chưa kịp', 'chưa tính', 'chưa được tính', 'chưa phản hồi', 'lệnh đã bấm', 'lệnh đã gửi', 'áp lại', 'các lệnh', 'thao tác đã'], hint: 'Sau đó các phím vừa bấm được xử lý ra sao?' } ],
          model: 'Có, ở dự đoán phía client: khôi phục bản mới nhất từ server, rồi chạy lại các Intent chưa được xác nhận bằng predict. Trạng thái là phần Memento, Intent là phần gần với Command.' },
        { q: 'Vậy Memento khác gì Prototype? Cả hai đều là bản sao.', wrong: [{ any: ['prototype chỉ là dữ liệu', 'prototype là dữ liệu', 'prototype thì chỉ là dữ liệu', 'prototype phải đưa lại', 'prototype để khôi phục', 'prototype dùng để khôi phục'], fix: 'Prototype tạo ra một đối tượng mới, dùng được ngay.' }, { any: ['memento tạo đối tượng mới', 'memento tạo ra đối tượng mới', 'memento tạo ra một đối tượng mới', 'memento tạo object mới', 'memento tạo ra object mới', 'memento cho đối tượng mới', 'memento là đối tượng mới', 'memento dùng được ngay', 'memento là nhân bản'], fix: 'Memento chỉ là dữ liệu cất đi, phải đưa lại cho Originator đọc.' }], points: [
          { id: 'pro', label: 'Prototype cho đối tượng mới dùng được ngay', w: 5, any: ['đối tượng mới', 'dùng được ngay', 'dùng ngay', 'hoạt động độc lập', 'object mới', 'clone', 'tạo đối tượng', 'đối tượng đầy đủ', 'nhân bản', 'đối tượng thứ hai', 'bản thứ hai', 'được liền', 'xài được', 'xài liền', 'dùng luôn', 'thêm một đối tượng', 'thêm một object', 'đối tượng khác', 'bản sao hoạt động', 'tạo bản sao', 'một object nữa', 'sinh ra', 'độc lập', 'thêm con', 'thêm một con'], hint: 'Kết quả của `clone()` là gì?' },
          { id: 'dat', label: 'Memento chỉ là dữ liệu, cần Originator đọc', w: 5, any: ['chỉ là dữ liệu', 'dữ liệu', 'originator', 'không tự chạy', 'phải đưa lại', 'thụ động', 'để khôi phục', 'không dùng trực tiếp', 'data', 'nạp lại', 'để dành', 'cất đó', 'cất đi', 'không hoạt động', 'trả lại cho', 'đưa lại cho', 'để phục hồi', 'để undo', 'để quay lại'], hint: 'Một mình bản lưu có làm được gì không?' } ],
          model: 'Prototype tạo ra một đối tượng mới, đầy đủ và dùng được ngay. Memento chỉ là dữ liệu thụ động, phải đưa lại cho Originator đọc để khôi phục.' },
      ] },
    { id: 'mem-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Memento ở đâu? Chỉ rõ Originator, Memento, Caretaker, và vì sao báo cáo ghi là biến thể.',
      points: [
        { id: 'feat', label: 'Tính năng: đồng bộ trận bóng rổ trực tuyến', w: 1, any: ['bóng rổ', 'trận đấu', 'trực tuyến', 'online', 'đồng bộ', '1v1'], hint: 'Tính năng nào của game?' },
        { id: 'org', label: 'Originator là MatchSim', w: 3, any: ['matchsim', 'match sim', 'match_sim', 'originator là lớp mô phỏng'], hint: 'Class nào là trận đấu, tự chụp mình và tự đọc lại?' },
        { id: 'mem', label: 'Memento là dãy byte PackedByteArray', w: 2, any: ['packedbytearray', 'dãy byte', 'mảng byte', 'chuỗi byte', 'byte array', 'bytes', '209 byte', 'đống byte', 'mớ byte', 'cục byte', 'thành byte', 'ra byte'], hint: 'Bản chụp gửi qua mạng trông như thế nào?' },
        { id: 'care', label: 'Caretaker là MatchClient', w: 2, any: ['matchclient', 'match client', 'match_client'], hint: 'Ở máy người chơi, class nào giữ các bản chụp?' },
        { id: 'var', label: 'Nêu lý do là biến thể', w: 2, any: ['không có class memento', 'không có lớp memento', 'không có class riêng', 'không có lớp riêng', 'không phải undo', 'không phải hoàn tác', 'không dùng để undo', 'không để undo', 'đối tượng khác', 'matchsim khác', 'máy khác', 'đồng bộ mạng', 'không làm class memento', 'không có class', 'không có lớp', 'không phải để undo', 'chứ không undo', 'không undo', 'không để người dùng quay lại', 'không phải để hoàn tác', 'bản khác', 'không cùng đối tượng', 'không cùng một đối tượng', 'thiếu class memento', 'chưa có class memento', 'để đồng bộ', 'chứ không phải undo', 'chứ không phải để'], hint: 'So với sơ đồ chuẩn thì thiếu hoặc khác điều gì?' },
      ],
      wrong: [
        { any: ['matchclient là originator', 'originator là matchclient', 'match client là originator', 'originator là match client', 'matchclient tự chụp', 'match client tự chụp'], fix: '`MatchClient` chỉ giữ các bản chụp, nên là Caretaker.' },
        { any: ['caretaker là matchsim', 'matchsim là caretaker', 'caretaker là match sim', 'match sim là caretaker', 'matchsim chỉ giữ', 'match sim chỉ giữ'], fix: '`MatchSim` là trận đấu, tự chụp và tự đọc lại, nên là Originator.' },
        { any: ['dùng memento để lưu tiến trình', 'dùng memento để lưu game', 'dùng memento để save', 'lưu tiến trình người chơi xuống', 'accountstore là originator', 'accountstore là caretaker'], fix: 'Game không có file save cục bộ. Memento ở đây là ảnh chụp **trận đấu** gửi qua mạng.' },
      ],
      model: 'Memento nằm ở trận bóng rổ trực tuyến. Originator là MatchSim, tức là trận đấu, nó tự chụp mình và tự đọc lại. Memento là bản chụp, viết thành một dãy byte. Caretaker là MatchClient ở máy người chơi, giữ tối đa 12 bản. Trên server, ServerMatch cho chụp 20 lần mỗi giây rồi gửi đi. Báo cáo ghi biến thể vì ba lý do: không có class Memento riêng, chụp ở server nhưng dựng lại ở máy người chơi, và mục đích là đồng bộ mạng chứ không phải hoàn tác.',
      memo: 'MatchSim chụp, MatchClient giữ, dãy byte là bản chụp.',
      follow: [
        { miss: 'var', q: 'Báo cáo ghi mức độ “Biến thể”. Thiếu gì so với Memento chuẩn?', points: [
          { id: 'cls', label: 'Không có class Memento riêng', w: 4, any: ['class riêng', 'lớp riêng', 'class memento', 'lớp memento', 'chỉ là dãy byte', 'chỉ là byte', 'mảng byte', 'chuỗi byte', 'thiếu class', 'không đóng gói thành class', 'chưa có class', 'byte trần'], hint: 'Bản chụp có class riêng như `Snapshot` trong ví dụ không?' },
          { id: 'oth', label: 'Khôi phục ở đối tượng khác', w: 3, any: ['đối tượng khác', 'máy khác', 'matchsim khác', 'client khôi phục', 'phía client', 'máy người chơi', 'không cùng một đối tượng', 'không cùng đối tượng', 'không phải cùng đối tượng', 'chụp ở server', 'bên kia', 'hai máy', 'đối tượng kia', 'nơi khác', 'bản matchsim', 'client mới'], hint: 'Đối tượng chụp và đối tượng khôi phục có là một không?' },
          { id: 'pur', label: 'Để đồng bộ mạng, không phải undo', w: 3, any: ['đồng bộ', 'không phải undo', 'không undo', 'không phải hoàn tác', 'qua mạng', 'thấy giống nhau', 'giống nhau giữa', 'không phải để', 'không để undo', 'không dùng để undo', 'gửi trạng thái', 'mục đích khác', 'cho khớp'], hint: 'Dùng bản lưu để làm gì?' } ],
          model: 'Không có class Memento riêng mà chỉ là dãy byte; bản lưu được khôi phục ở một MatchSim khác, trên máy người chơi; và mục đích là đồng bộ mạng, không phải undo.' },
        { q: '`MatchClient` cũng cầm bản chụp. Sao em không gọi nó là Originator?', wrong: [{ any: ['matchclient tự chụp', 'match client tự chụp', 'matchclient là originator', 'match client là originator', 'matchclient mới là originator', 'matchclient tự đọc'], fix: '`MatchClient` không chụp và không đọc bên trong. Nó chỉ giữ.' }, { any: ['matchsim chỉ giữ', 'match sim chỉ giữ', 'matchsim chỉ cất', 'matchsim là caretaker', 'match sim là caretaker', 'matchsim mới là caretaker'], fix: '`MatchSim` là bên tự chụp và tự đọc lại, không phải bên giữ.' }], points: [
          { id: 'hold', label: 'MatchClient chỉ giữ và đưa lại, không đọc bên trong', w: 5, any: ['chỉ giữ', 'chỉ cất', 'chỉ cầm', 'chỉ lưu', 'giữ hộ', 'giữ giúp', 'đưa lại', 'trả lại', 'không đọc', 'không mở', 'không biết bên trong', 'không hiểu', 'caretaker', 'nơi giữ', 'người giữ', 'không tự chụp'], hint: 'Nó giống ai trong câu chuyện: bạn hay Nam?' },
          { id: 'who', label: 'MatchSim mới là bên tự chụp và tự đọc', w: 5, any: ['matchsim', 'match sim', 'trận đấu tự', 'trận tự', 'originator phải tự', 'originator là bên tự', 'người chụp là'], hint: 'Ai là bên tự chụp và tự đọc lại?' } ],
          model: 'Vì MatchClient chỉ giữ bản chụp và đưa lại khi cần, nó không đọc bên trong, giống Nam giữ hộp. Bên tự chụp và tự đọc lại là MatchSim, nên MatchSim mới là Originator.' },
      ] },
    { id: 'mem-v4', level: 'ung-dung', s: 'own', q: 'Nhìn đoạn code này, hãy giải thích từng bước client xử lý nhân vật của chính người chơi. Vì sao phải khôi phục rồi lại dự đoán?',
      points: [
        { id: 'res', label: 'Khôi phục bản mới nhất của server vào _latest', w: 3, any: ['bản mới nhất', 'snapshot mới nhất', 'trạng thái mới nhất', '_latest', 'restore bản', 'khôi phục bản', 'back()', 'trạng thái server', 'trạng thái của server', 'bản server', 'snapshot cuối', 'snapshot server', 'nạp trạng thái', 'bản lưu mới nhất', 'bản cuối', 'nạp lại trạng thái', 'nạp lại bản', 'bản chụp mới nhất', 'khôi phục về', 'restore về', 'restore vào'], hint: 'Dòng đầu tiên khôi phục bản nào?' },
        { id: 'drop', label: 'Bỏ các Intent server đã áp dụng', w: 2, any: ['đã xác nhận', 'đã áp dụng', 'đã xử lý', 'đã trả lời', 'last_seq', 'pop_front', 'server đã nhận', 'server xử lý', 'đã được xác nhận', 'bỏ + server xác nhận', 'server đã tính', 'đã tính rồi', 'server tính rồi', 'bỏ các intent', 'bỏ những intent', 'loại các', 'loại bỏ', 'xóa các intent', 'bỏ mấy intent', 'bỏ các lệnh', 'bỏ đi những', 'bỏ những lệnh', 'server biết rồi'], hint: 'Vòng `while` loại bỏ những thao tác nào?' },
        { id: 'pred', label: 'Chạy lại các Intent còn chờ bằng predict()', w: 3, any: ['predict', 'chạy lại', 'áp dụng lại', 'replay', 'mô phỏng lại', 'phát lại', 'dự đoán lại', 'dự đoán tiếp', 'dự đoán trước', 'dự đoán + intent', 'dự đoán + lệnh', 'đoán lại', 'chạy tiếp', 'đoán tiếp', 'áp lại', 'tính tiếp', 'cho chạy'], hint: 'Các thao tác còn lại trong `_pending` được làm gì?' },
        { id: 'why', label: 'Lý do: phản hồi ngay dù có độ trễ, mà vẫn theo server', w: 2, any: ['phản hồi ngay', 'độ trễ', 'ngay lập tức', 'không bị trễ', 'không phải chờ', 'không chờ', 'mượt', 'lag', 'server quyết định', 'server đúng', 'sửa sai', 'dự đoán sai', 'khỏi chờ', 'chờ mạng', 'chờ server', 'phải đợi', 'khỏi đợi', 'không đợi', 'đợi server', 'đợi mạng', 'đợi một', 'đoán sai', 'sai so với server', 'theo server', 'server là chuẩn', 'server mới là', 'thấy ngay', 'phản ứng ngay', 'đợi mới', 'không phải đợi', 'chuẩn là server', 'tin server', 'lệch với server', 'mạng chậm', 'nhạy hơn', 'được sửa'], hint: 'Nếu chỉ vẽ theo server, người chơi bấm phím sẽ thấy gì?' },
      ],
      wrong: [{ any: ['client quyết định kết quả', 'server làm theo client', 'gửi vị trí lên server', 'cập nhật theo client', 'nghe theo client', 'client tự quyết định kết quả'], fix: 'Client chỉ **đoán để vẽ**. Server mới quyết định, client gửi thao tác (`Intent`) chứ không gửi vị trí.' }],
      model: 'Đầu tiên client khôi phục bản mới nhất vào _latest, tức trạng thái server đã xác nhận. Vòng while bỏ các Intent server đã áp dụng, dựa vào last_seq. Nếu trận chưa kết thúc, predict chạy lại các Intent còn chờ, tối đa ba mươi, để nhân vật phản hồi ngay dù mạng có độ trễ. Cuối cùng chép nhân vật đó sang sim để vẽ. Nhịp sau lại khôi phục từ đầu, nên dự đoán sai sẽ tự được sửa theo server.',
      memo: 'Lùi về sự thật, bỏ việc đã xong, đoán phần còn lại.',
      follow: [
        { miss: 'pred', q: 'Sau khi khôi phục mà không gọi `predict()` thì người chơi thấy gì?', points: [
          { id: 'late', label: 'Nhân vật phản ứng trễ hoặc giật lùi', w: 10, any: ['trễ', 'lag', 'giật', 'lùi lại', 'delay', 'không phản hồi ngay', 'phải chờ', 'phải đợi', 'đợi server', 'chờ server', 'một lúc sau', 'một lúc mới', 'cảm giác ì', 'rất ì', 'bị chậm', 'chậm hơn', 'chậm một', 'chậm lại', 'phản ứng chậm', 'phản hồi chậm', 'di chuyển chậm', 'chậm trễ', 'đứng yên', 'bấm một hồi', 'không chạy ngay', 'không nhúc nhích ngay', 'không di chuyển ngay', 'khó chịu', 'ì ạch', 'mới thấy', 'mới chạy', 'mới đi', 'mới bước', 'bị khựng', 'khựng lại'], hint: 'Bản của server mới nhất đã gồm phím vừa bấm chưa?' } ],
          model: 'Bấm phím xong phải chờ server trả lời mới thấy nhân vật chạy, tức là bị trễ đúng bằng độ trễ mạng.' },
        { q: 'Nếu bỏ dòng `_latest.restore(…)` mà vẫn gọi `predict()` mỗi nhịp thì sao?', points: [
          { id: 'dup', label: 'Các Intent đang chờ bị áp dụng lặp lại, nhân vật chạy sai', w: 6, any: ['lặp lại', 'cộng dồn', 'hai lần', 'nhiều lần', 'chạy xa', 'chạy nhanh', 'chồng', 'áp dụng lại', 'lệch', 'bị dồn', 'dồn lại', 'cộng thêm', 'thêm mỗi nhịp', 'vọt', 'quá đà', 'mỗi nhịp + thêm', 'chạy vèo', 'sai vị trí', 'tích lũy', 'tăng dần', 'nhân lên', 'chạy lố', 'bay đi', 'bị trôi', 'gấp nhiều'], hint: 'Intent còn trong `_pending` được chạy ở nhịp này, nhịp sau có chạy nữa không?' },
          { id: 'base', label: 'Không còn mốc đúng của server để sửa sai', w: 4, any: ['server', 'mốc', 'không sửa', 'sai mãi', 'xác nhận', 'sự thật', 'trạng thái đúng', 'không có gốc', 'điểm gốc', 'kéo về', 'gốc chuẩn', 'sai số'], hint: '`_latest` lấy trạng thái đúng từ đâu?' } ],
          model: 'Cùng một Intent còn chờ sẽ bị áp dụng nhiều lần, nhân vật chạy nhanh và xa hơn thật. Hơn nữa _latest không bao giờ trở về mốc đúng của server.' },
      ] },
    { id: 'mem-v5', level: 'tinh-huong', s: 'athWrite', q: 'Nhóm muốn thêm “số lần phạm lỗi” cho mỗi vận động viên và hiện lên màn hình cả hai người. Em sửa những đâu trong phần trạng thái, và sai sót nào dễ xảy ra nhất?',
      points: [
        { id: 'both', label: 'Sửa cả write() và read() của AthleteState', w: 4, any: ['write + read', 'ghi + đọc', 'cả hai hàm', 'cả hai phương thức', 'cả write', 'snapshot + restore', 'hai phương thức', 'hai hàm'], hint: 'Ghi thêm thì ai phải đọc thêm?' },
        { id: 'order', label: 'Đúng cùng vị trí và cùng kích thước', w: 4, any: ['thứ tự', 'cùng vị trí', 'đúng vị trí', 'cùng chỗ', 'cùng kích thước', 'cùng kiểu', 'lệch', 'khớp', 'số byte', 'trình tự', 'sai chỗ', 'đặt sai', 'đọc nhầm', 'một byte mà đọc', 'cùng số byte', 'đúng chỗ', 'tương ứng'], hint: 'Trong dãy byte không có tên thuộc tính. Vậy điều gì cho biết byte nào là gì?' },
        { id: 'keep', label: 'Nơi giữ và gửi không phải sửa; định dạng đổi thì nâng phiên bản giao thức', w: 2, any: ['matchclient không', 'servermatch không', 'tầng mạng không', 'lớp mạng không', 'netprotocol', 'phiên bản', 'version', 'giao thức', 'matchclient + không phải sửa', 'matchclient + không cần sửa', 'matchclient + không đổi', 'matchclient + không đụng tới', 'chỗ giữ + không', 'nơi giữ + không', 'nơi gửi + không', 'matchclient + khỏi sửa', 'matchclient + khỏi đụng', 'matchclient + chỉ giữ', 'matchclient + không quan tâm', 'không đụng tới matchclient', 'nâng version'], hint: 'Class cất giữ và gửi dãy byte có cần biết thuộc tính mới không?' },
      ],
      wrong: [{ any: ['không cần sửa restore', 'không cần sửa read', 'chỉ cần sửa write', 'tự động được lưu', 'tự động có trong', 'chỉ cần sửa snapshot', 'chỉ phải sửa write', 'chỉ sửa write là', 'chỉ sửa snapshot là', 'sẽ tự động lưu', 'được tự động lưu', 'snapshot tự động lưu', 'restore tự động', 'tự động lưu luôn', 'godot tự hiểu', 'tự hiểu theo tên'], fix: 'Không có gì tự động. Ghi thêm mà không đọc thêm thì mọi giá trị phía sau bị lệch.' }],
      model: 'Em thêm thuộc tính vào AthleteState, rồi sửa cả hai phương thức write và read: ghi thêm và đọc thêm ở cùng vị trí, cùng kích thước. Lỗi dễ gặp nhất là lệch thứ tự, vì dãy byte không có tên thuộc tính; đọc lệch thì không có lỗi báo mà trận đấu sai âm thầm. MatchClient và ServerMatch không phải sửa phần cất và gửi. Vì định dạng gửi qua mạng đã đổi, em nâng NetProtocol.VERSION, rồi viết test khôi phục và so lại từng byte.',
      memo: 'Ghi một, đọc một, cùng chỗ.',
      follow: [
        { miss: 'order', q: 'Em thêm một dòng `put_u8` vào giữa `write()` mà quên `read()`. Hậu quả cụ thể?', points: [
          { id: 'shift', label: 'Mọi giá trị phía sau lệch một byte, đọc ra sai', w: 7, any: ['lệch', 'phía sau', 'đọc sai', 'sai hết', 'vô nghĩa', 'đọc nhầm', 'bị dịch', 'dịch đi', 'dịch một', 'xê đi', 'xê dịch', 'vô lý', 'ra bậy', 'sai lung tung', 'bị xô', 'xô lệch', 'trượt', 'sai theo', 'hỏng hết', 'nhảy một', 'sai vị trí', 'thành số khác', 'loạn', 'lộn xộn', 'nhầm chỗ'], hint: 'Byte thừa đó sẽ được đọc thành cái gì?' },
          { id: 'quiet', label: 'Không có lỗi báo, chỉ test phát hiện', w: 3, any: ['không báo lỗi', 'không có lỗi', 'âm thầm', 'test', 'kiểm thử', 'khó phát hiện', 'không báo gì', 'không ném lỗi', 'không hề báo', 'không thấy báo', 'khó biết', 'im lặng', 'không hiện lỗi', 'không có thông báo', 'không văng lỗi', 'chẳng báo', 'không crash', 'vẫn chạy', 'không ai biết'], hint: '`restore()` có kiểm tra gì không?' } ],
          model: 'Từ chỗ đó trở đi mọi giá trị bị lệch một byte nên đọc ra sai, kể cả vận động viên thứ hai và quả bóng. Không có lỗi báo, phải có test mới phát hiện.' },
        { q: 'Người chơi còn bản game cũ thì `restore()` có nhận ra định dạng mới không?', points: [
          { id: 'no', label: 'restore() không kiểm tra phiên bản', w: 5, any: ['không nhận ra', 'không tự nhận', 'không thể nhận', 'không kiểm tra', 'không biết', 'không có phiên bản', 'không phát hiện', 'dạ không', 'không phân biệt', 'không ghi phiên bản', 'không có ghi', 'không có số phiên bản', 'cứ đọc', 'đọc đại', 'mù', 'không hay biết', 'byte nào cũng đọc', 'đọc byte đó', 'không hiểu', 'không có thông tin', 'không thể biết'], hint: 'Trong dãy byte có số phiên bản không?' },
          { id: 'hand', label: 'Phiên bản được so lúc kết nối bằng NetProtocol.VERSION', w: 5, any: ['netprotocol', 'version', 'phiên bản giao thức', 'lúc kết nối', 'khi kết nối', 'bắt tay', 'giao thức', 'số phiên bản', 'so phiên bản', 'kiểm tra phiên bản', 'khác phiên bản', 'lúc vào server', 'lúc vào phòng', 'từ chối', 'không cho vào', 'không cho chơi', 'bắt cập nhật', 'bản cũ + chặn'], hint: 'Server chặn bản game cũ ở bước nào?' } ],
          model: 'Bản thân restore không kiểm tra. Game chặn sớm hơn: lúc kết nối hai bên so NetProtocol.VERSION, khác phiên bản thì không vào được. Vì vậy đổi định dạng phải nâng số này.' },
      ] },
    { id: 'mem-v6', level: 'tinh-huong', s: 'back', q: 'Đang thi đấu thì một bạn mất Wi-Fi 10 giây rồi vào lại. Client của bạn ấy dựng lại trận đấu bằng cách nào? Có cần phát lại 10 giây đã mất không?',
      points: [
        { id: 'send', label: 'Server chụp trạng thái hiện tại và gửi khi vào lại', w: 4, any: ['_send_started', 'gửi snapshot', 'gửi bản', 'chụp trạng thái', 'chụp lại', 'trạng thái hiện tại', 'snapshot mới', 'gửi trạng thái', 'sim.snapshot', 'bản mới nhất', 'snapshot hiện tại', 'snapshot + gửi', 'chụp + gửi', 'trạng thái lúc này', 'trạng thái lúc đó', 'tình trạng', 'server + chụp', 'server + snapshot', 'server + bản mới', 'trạng thái mới nhất', 'trạng thái bây giờ', 'hiện tại + gửi', 'gửi nguyên'], hint: '`rejoin()` gọi hàm gì ở cuối?' },
        { id: 'rest', label: 'Client tạo MatchSim và khôi phục từ bản đó', w: 3, any: ['restore', 'khôi phục', 'matchclient mới', 'dựng lại', 'tạo matchclient', 'nạp lại', 'nạp vào', 'nạp bản', 'nạp snapshot', 'nạp trạng thái', 'load', 'nạp', 'phục hồi', 'tạo lại trận', 'đọc bản'], hint: 'Client làm gì với dãy byte nhận được?' },
        { id: 'full', label: 'Không cần phát lại vì bản lưu chứa trọn trạng thái', w: 3, any: ['không cần phát lại', 'không phát lại', 'không phải phát lại', 'không cần chạy lại', 'không cần 10 giây', 'không cần replay', 'trọn trạng thái', 'toàn bộ trạng thái', 'đầy đủ trạng thái', 'đủ trạng thái', 'cả trận', 'không cần lịch sử', 'đủ hết', 'đủ thông tin', 'toàn bộ trận', 'chứa hết', 'chứa đủ', 'có hết', 'không cần phát', 'khỏi phát lại', 'khỏi cần', 'bỏ qua 10 giây', 'không cần xem lại', 'không cần biết 10 giây', 'không cần chiếu lại', 'không cần tua', 'trọn vẹn', 'đầy đủ', 'nguyên trận', 'toàn bộ thông tin', 'đủ mọi', 'không cần gửi lại', 'không cần lặp lại'], hint: 'Bản lưu là danh sách thay đổi hay là toàn bộ trạng thái?' },
      ],
      wrong: [
        { any: ['server gửi lại toàn bộ intent', 'phát lại toàn bộ thao tác', 'phải phát lại 10 giây', 'cần phát lại 10 giây', 'gửi lại các thao tác', 'gửi lại toàn bộ thao tác', 'phải phát lại mười giây', 'cần phát lại mười giây'], fix: 'Không phát lại. Một bản lưu đã là **toàn bộ** trạng thái ở thời điểm hiện tại.' },
        { any: ['trận tạm dừng', 'trận dừng lại chờ', 'server dừng trận', 'trận sẽ dừng', 'trận sẽ tạm dừng', 'tạm dừng để chờ'], fix: 'Trận không dừng: máy tính chơi thay ghế đó, người chơi có 30 giây để quay lại.' },
      ],
      model: 'Khi rớt mạng, ghế được giữ 30 giây và máy tính chơi thay. Lúc vào lại, rejoin gắn lại ghế rồi gọi _send_started, hàm này chụp trạng thái hiện tại bằng sim.snapshot và gửi đi. Client tạo MatchClient mới, bên trong khôi phục từ dãy byte đó và chơi tiếp. Không cần phát lại mười giây đã mất, vì bản lưu chứa trọn trạng thái, không phải danh sách thay đổi. Người vào xem giữa trận cũng dùng đúng cơ chế này.',
      memo: 'Một bản lưu là đủ, không cần quá khứ.',
      follow: [
        { q: 'Nếu server chỉ gửi phần thay đổi để tiết kiệm băng thông thì được gì, mất gì?', points: [
          { id: 'gain', label: 'Được: nhẹ hơn', w: 4, any: ['nhẹ hơn', 'tiết kiệm', 'ít byte', 'nhỏ hơn', 'giảm băng thông', 'ít dữ liệu', 'gói nhỏ', 'đỡ tốn', 'bớt tốn', 'ít tốn', 'gọn hơn', 'gọn lại', 'đỡ băng thông', 'đỡ mạng', 'dữ liệu + giảm', 'giảm dung lượng', 'giảm xuống', 'bớt dữ liệu', 'gửi ít', 'gói gọn', 'nhẹ mạng', 'ít tốn băng thông', 'nhỏ lại', 'gói tin nhỏ'], hint: 'Mỗi gói tin sẽ thế nào?' },
          { id: 'lose', label: 'Mất: phải có đủ và đúng thứ tự, mất gói là sai', w: 6, any: ['mất gói', 'đúng thứ tự', 'thứ tự', 'thiếu một', 'phức tạp', 'bản gốc', 'bản đầy đủ', 'phải có đủ', 'vào giữa trận', 'vào giữa', 'giữa chừng', 'không có gốc', 'đúng trình tự', 'phụ thuộc lẫn nhau', 'phải nhận đủ', 'rớt gói', 'rớt một gói', 'mất một gói', 'mất 1 gói', 'bị rơi', 'làm rơi', 'gói + bị mất', 'rớt mất', 'sai luôn', 'sai theo', 'lệch luôn', 'trình tự', 'phụ thuộc gói trước', 'phụ thuộc vào gói', 'thiếu gói', 'thiếu bản', 'cần bản', 'nối tiếp'], hint: 'Một gói bị mất trên đường thì các gói sau còn dùng được không?' } ],
          model: 'Gói tin nhẹ hơn. Đổi lại phải nhận đủ và đúng thứ tự, mất gói là sai, và người vào giữa trận vẫn cần một bản đầy đủ. Hiện một bản chỉ 209 byte nên gửi trọn là hợp lý.' },
      ] },
    { id: 'mem-v7', level: 'phan-bien', kind: 'bay', q: 'Tài liệu thiết kế của nhóm em ghi Memento “không dùng”, lý do là game không lưu tiến trình trên máy người chơi. Báo cáo lại nói có dùng Memento. Ai nói đúng?',
      points: [
        { id: 'scope', label: 'Dòng tài liệu nói về lưu và tải game cục bộ', w: 4, any: ['cục bộ', 'local save', 'lưu game', 'lưu trò chơi', 'lưu tiến trình', 'file save', 'save game', 'save/load', 'lưu vào máy', 'file trên máy', 'cất trên máy', 'lưu và tải', 'lưu trên máy', 'save trên máy', 'save ở máy', 'lưu ở máy', 'lưu xuống máy', 'lưu dưới máy', 'file lưu', 'lưu xuống file', 'lưu tiến độ'], hint: 'Tài liệu nêu lý do gì? Nó đang nói về tính năng nào?' },
        { id: 'match', label: 'Báo cáo nói về ảnh chụp trận đấu trực tuyến', w: 3, any: ['matchsim', 'trận đấu', 'trận bóng rổ', 'trực tuyến', 'qua mạng', 'online', 'đồng bộ', 'bóng rổ', 'trận online', 'đấu mạng', 'snapshot + trận'], hint: 'Báo cáo nói Memento nằm ở tính năng nào?' },
        { id: 'honest', label: 'Thừa nhận là biến thể, nhận diện khi phân tích chứ tài liệu không gọi tên', w: 3, any: ['biến thể', 'nhận diện', 'không gọi tên', 'không gọi là memento', 'không ghi là memento', 'đối chiếu', 'phân tích code', 'sau khi viết', 'không chủ đích', 'không chủ định', 'chưa cập nhật', 'sau này mới', 'gọi là snapshot', 'lúc đầu chỉ', 'nhìn lại', 'về sau', 'mới nhận ra', 'nhận ra', 'không cố ý', 'không gọi đó là', 'tài liệu chỉ gọi', 'chưa gọi tên'], hint: 'Khi viết code, nhóm có gọi nó là Memento không? Báo cáo ghi mức độ gì?' },
      ],
      wrong: [
        { any: ['báo cáo viết sai', 'thầy đúng, không có memento', 'báo cáo sai rồi', 'báo cáo bị sai', 'báo cáo ghi sai', 'dạ báo cáo sai', 'báo cáo ghi nhầm', 'dự án không có memento', 'không dùng memento ở đâu'], fix: 'Đừng bỏ cuộc ngay. Hai câu nói về hai tính năng khác nhau: file save cục bộ và trận đấu qua mạng.' },
        { any: ['tài liệu viết sai', 'tài liệu đó sai', 'tài liệu bị sai', 'tài liệu đó bị sai', 'tài liệu ghi sai', 'tài liệu sai rồi', 'dạ tài liệu sai', 'tài liệu ghi nhầm'], fix: 'Tài liệu không sai trong phạm vi của nó: game thật sự không có file save cục bộ.' },
      ],
      model: 'Thưa thầy, cả hai đều đúng vì nói về hai chuyện khác nhau. Tài liệu nói về lưu tiến trình trên máy người chơi. Nhóm từng làm phần đó theo Memento, sau gỡ bỏ vì dữ liệu tài khoản chuyển lên server. Báo cáo nói về trận bóng rổ trực tuyến, nơi trận đấu tự chụp và tự đọc lại. Em cũng nói thật: lúc viết code nhóm chỉ gọi đó là snapshot. Khi viết báo cáo, đối chiếu lại nhóm mới nhận ra Memento, và chỉ ghi là biến thể.',
      memo: '“Không dùng” là chuyện file lưu trên máy, không phải trận đấu.',
      follow: [
        { miss: 'honest', q: 'Vậy lúc viết phần chụp trận đấu, nhóm có chủ định áp dụng Memento không?', points: [
          { id: 'no', label: 'Nói thật: tài liệu không ghi vậy, nhận diện về sau', w: 6, any: ['không ghi', 'không chủ định', 'không chủ đích', 'nhận diện', 'về sau', 'sau này', 'khi viết báo cáo', 'đối chiếu', 'chỉ gọi là snapshot', 'giải bài toán', 'dạ không', 'lúc đó chỉ', 'ban đầu chỉ', 'sau mới', 'thật là không', 'thật ra không', 'thật thì không', 'không cố ý', 'không nghĩ tới', 'chưa nghĩ tới', 'không có chủ', 'nhìn lại mới', 'mới nhận ra', 'nhận ra', 'tình cờ', 'không hẳn'], hint: 'Nhóm nghĩ tới tên Memento lúc viết code hay lúc viết báo cáo?' },
          { id: 'ok', label: 'Pattern xét theo cấu trúc và ý định của code, không theo tên', w: 4, any: ['cấu trúc', 'vai trò', 'ý định', 'không phụ thuộc tên', 'không cần đặt tên', 'đặt tên', 'tên gọi', 'bản chất', 'đâu nhìn tên', 'không nhìn tên', 'đóng vai', 'đóng đúng vai', 'giải quyết vấn đề gì', 'chia việc', 'trách nhiệm', 'cách chia', 'cách làm việc', 'mục đích', 'cách hoạt động', 'tên gì cũng', 'tên không quan trọng', 'không quan trọng tên', 'theo tên'], hint: 'Code không ghi chữ Memento thì có còn là Memento không?' } ],
          model: 'Tài liệu lúc đó chỉ gọi là snapshot để giải bài toán mạng. Nhóm nhận diện Memento về sau, khi đối chiếu. Pattern được xét theo vai trò và ý định của code, không theo tên gọi.' },
        { q: 'Vậy có nên sửa dòng tài liệu đó không?', points: [
          { id: 'yes', label: 'Nên bổ sung cho rõ', w: 5, any: ['nên sửa', 'nên ghi', 'nên bổ sung', 'nên cập nhật', 'nên làm rõ', 'cần sửa', 'ghi rõ', 'bổ sung', 'cập nhật', 'làm rõ', 'chú thích', 'ghi thêm', 'nên chỉnh', 'nên thêm', 'viết lại cho rõ', 'sửa lại', 'chỉnh lại', 'thêm một câu', 'thêm một dòng', 'nói rõ', 'viết rõ', 'dạ nên', 'em sẽ sửa'], hint: 'Giữ nguyên dòng đó thì có hại gì?' },
          { id: 'why', label: 'Nêu phạm vi, để người đọc khỏi hiểu nhầm', w: 5, any: ['phạm vi', 'cục bộ', 'hiểu nhầm', 'hiểu lầm', 'gây nhầm', 'người đọc', 'mâu thuẫn', 'local save', 'file save', 'save game', 'lưu game', 'khỏi tưởng', 'tưởng cả', 'tưởng dự án', 'dễ tưởng', 'tưởng nhầm', 'dễ nhầm', 'nhầm lẫn', 'khỏi nhầm', 'rõ ràng hơn', 'trái ngược', 'đọc vào', 'save cục bộ', 'trận online', 'chỉ nói về'], hint: 'Người đọc sau này sẽ hiểu dòng đó thế nào?' } ],
          model: 'Nên bổ sung cho rõ phạm vi, để người đọc khỏi hiểu nhầm: không dùng cho lưu game cục bộ, còn trận đấu trực tuyến thì có dùng, ở dạng biến thể.' },
      ] },
    { id: 'mem-v8', level: 'phan-bien', s: 'snap', q: 'Tôi thấy đây chỉ là serialization để gửi qua mạng: không có undo, không có class Memento, lại khôi phục ở máy khác. Sao em dám gọi là Memento?',
      points: [
        { id: 'admit', label: 'Thừa nhận khác chuẩn: đây là biến thể', w: 2, any: ['biến thể', 'không phải chuẩn', 'không đúng chuẩn', 'khác chuẩn', 'chưa đủ chuẩn', 'thừa nhận', 'thầy nói đúng', 'đúng là', 'không hoàn toàn', 'không chuẩn', 'chưa chuẩn', 'không giống sách', 'không giống trong sách', 'công nhận', 'em đồng ý', 'chưa đầy đủ', 'không đầy đủ', 'thiếu class', 'thầy đúng'], hint: 'Báo cáo ghi mức độ gì?' },
        { id: 'how', label: 'Serialization là cách ghi; Memento là cách chia vai', w: 3, any: ['cách ghi', 'kỹ thuật', 'phương tiện', 'công cụ', 'cách cài đặt', 'cách lưu', 'cơ chế', 'chia vai', 'phân vai', 'phân chia vai trò', 'head first', 'phân vai trò', 'chia vai trò', 'về vai trò', 'trách nhiệm', 'ai chụp', 'ai giữ', 'cách biến', 'cách chuyển', 'cách đóng gói dữ liệu', 'định dạng', 'hình thức', 'cách đổi', 'phân công', 'ai làm gì', 'cách tổ chức', 'chỉ là phương pháp', 'khâu ghi', 'ai được đọc', 'bước chuyển'], hint: 'Serialization trả lời “bằng cách nào”. Memento trả lời câu gì?' },
        { id: 'roles', label: 'MatchSim tự ghi tự đọc, MatchClient chỉ giữ, không đọc byte', w: 3, any: ['tự ghi', 'tự đọc', 'tự chụp', 'tự khôi phục', 'không đọc', 'không giải mã', 'chỉ giữ', 'không mở', 'không biết bên trong', 'originator', 'tự xuất', 'tự nạp', 'không biết nội dung', 'không được biết nội dung', 'không được đọc', 'không hiểu byte', 'matchsim + snapshot + restore', 'chỉ cất', 'giữ mà không', 'giữ hộ', 'không hiểu nội dung', 'không cần biết bên trong', 'không đụng vào', 'không biết trong đó'], hint: 'Ai biết byte nào nghĩa là gì? Ai không biết?' },
        { id: 'back', label: 'Có quay về trạng thái cũ: _latest lùi về bản đã xác nhận mỗi nhịp', w: 2, any: ['lùi về', 'quay về', 'quay lại', 'trở về', 'trở lại', '_latest', 'mỗi nhịp', 'mỗi tick', 'rollback', 'bản đã xác nhận', 'xóa dự đoán', 'bỏ dự đoán', 'quay ngược', 'mỗi khung hình', 'quay trở', 'hủy phần đoán', 'bỏ phần đoán', 'bỏ phần đã đoán', 'xóa phần đã đoán', 'xóa phần đoán', 'bỏ phần dự đoán', 'đưa về'], hint: 'Trên client, đối tượng nào bị đưa trở lại trạng thái trước đó sau khi dự đoán?' },
      ],
      wrong: [
        { any: ['memento đầy đủ', 'hoàn toàn đúng chuẩn', 'khẳng định đây là memento chuẩn', 'dạ đây là memento chuẩn', 'theo em đây là memento chuẩn', 'đây là memento chuẩn vì', 'đây là memento chuẩn rồi', 'đây đúng là memento chuẩn', 'đã đúng chuẩn gof', 'vẫn đúng chuẩn gof'], fix: 'Đừng nói là chuẩn. Báo cáo ghi rõ **biến thể**; nhận điểm khác trước rồi mới bảo vệ.' },
        { any: ['serialization chính là memento', 'serialization nào cũng là memento', 'serialize chính là memento', 'vì cứ serialize', 'cứ serialize thì', 'cứ ra byte là memento', 'cứ chuyển + thành byte + thì gọi là memento'], fix: 'Không phải serialization nào cũng là Memento. `FootballSnapshot` cũng ra byte nhưng do class ngoài đọc từng thuộc tính.' },
      ],
      model: 'Thưa thầy, đúng là nó khác chuẩn nên nhóm ghi là biến thể. Nhưng serialization chỉ là kỹ thuật ghi trạng thái, chính Head First cũng gợi ý dùng nó để lưu; Memento là cách phân vai. Ở đây MatchSim tự ghi và tự đọc, MatchClient chỉ giữ mười hai bản, không giải mã byte nào. Và có việc quay về trạng thái cũ thật: mỗi nhịp, _latest lùi về bản server đã xác nhận, bỏ phần dự đoán trước đó, rồi mới dự đoán lại.',
      memo: 'Serialization là cách ghi, Memento là cách chia vai.',
      follow: [
        { miss: 'how', q: 'Bóng đá trong game cũng đưa trận đấu thành byte bằng `FootballSnapshot`. Em có gọi đó là Memento không?', points: [
          { id: 'no', label: 'Không, hoặc xa Memento hơn', w: 4, any: ['không gọi', 'không phải', 'xa hơn', 'chưa phải', 'dạ không', 'em không', 'không ạ', 'không vì', 'không do', 'không hẳn', 'không coi', 'không xem', 'không có originator', 'không giống'], hint: 'Trận bóng đá có tự chụp mình không?' },
          { id: 'why', label: 'Vì class ngoài đọc từng thuộc tính, trận đấu không tự ghi', w: 6, any: ['class ngoài', 'lớp ngoài', 'bên ngoài', 'class khác', 'lớp khác', 'đọc từng trường', 'không tự ghi', 'không tự chụp', 'từng thuộc tính', 'đứng ngoài', 'từ ngoài', 'lấy từng', 'đọc từng', 'copy từng', 'chép từng', 'không phải trận tự', 'class đó đọc', 'thằng khác', 'không tự làm', 'người khác', 'từng field', 'từng biến'], hint: 'Ai liệt kê các thuộc tính cần ghi?' } ],
          model: 'Không. Ở đó một class bên ngoài đọc từng thuộc tính của trận đấu và của cầu thủ, trận đấu không tự chụp mình. Cũng ra byte nhưng không có Originator theo nghĩa Memento.' },
        { q: 'GDScript không có `private`, ai cũng đọc được dãy byte. Vậy đóng gói ở chỗ nào?', points: [
          { id: 'conv', label: 'Chỉ là quy ước, ngôn ngữ không cưỡng chế', w: 5, any: ['quy ước', 'không cưỡng chế', 'không bắt buộc', 'không ép', 'không chặn', 'không tuyệt đối', 'convention', 'kỷ luật', 'không cấm', 'không ngăn', 'không có gì ngăn', 'quy tắc', 'thỏa thuận', 'tự giác', 'không có gì cấm', 'tự giữ', 'tự thống nhất', 'thống nhất với nhau', 'cam kết', 'tin nhau', 'ngôn ngữ không', 'không khóa', 'không bảo vệ tuyệt đối', 'nguyên tắc', 'thói quen'], hint: 'Có gì ngăn người khác giải mã dãy byte không?' },
          { id: 'one', label: 'Hiểu biết về định dạng nằm ở một chỗ, nơi giữ không phụ thuộc', w: 5, any: ['một chỗ', 'một nơi', 'trong matchsim', 'chỉ matchsim', 'không phụ thuộc', 'không phải sửa', 'định dạng', 'một file', 'trong một lớp', 'matchsim biết', 'không cần biết', 'không cần sửa', 'không cần đổi', 'không ảnh hưởng', 'tập trung', 'trong một class', 'gom lại', 'gom vào'], hint: 'Khi thêm thuộc tính, class nào không phải sửa?' } ],
          model: 'Đóng gói ở đây là quy ước, ngôn ngữ không cưỡng chế. Lợi ích thật là hiểu biết về định dạng chỉ nằm ở một chỗ, trong MatchSim và các phần của nó, nên nơi giữ không phụ thuộc vào từng thuộc tính.' },
        { q: 'Trong repo có chỗ nào chụp và khôi phục ngay trên một máy, không qua mạng không?', points: [
          { id: 'where', label: 'Màn tập bóng bàn (hoặc máy chơi bóng bàn)', w: 5, any: ['bóng bàn', 'pingpong', 'ping pong', 'màn tập', 'paddle', 'vợt'], hint: 'Xem `_set_up()` của màn tập bóng bàn.' },
          { id: 'what', label: 'Chụp vợt, tạo trận mới, khôi phục vợt', w: 5, any: ['trận mới', 'restore', 'khôi phục', 'giữ vị trí', 'giữ nguyên vợt', 'snapshot + vợt', 'snapshot + restore', 'chụp + vợt', 'lưu vị trí', 'lưu + vợt', 'nạp lại', 'nhớ vị trí', 'vị trí vợt', 'trận kế', 'quả mới', 'bóng mới', 'vợt không', 'quả kế tiếp', 'tạo lại trận'], hint: 'Chụp cái gì, trước khi làm gì?' } ],
          model: 'Có, ở màn tập bóng bàn: game chụp vợt của người chơi bằng snapshot, tạo trận mới cho quả bóng kế tiếp, rồi restore để vợt ở nguyên chỗ cũ.' },
      ] },
  ],

  cheat: {
    say: 'Trận bóng rổ trực tuyến chạy ở server. `MatchSim` tự chụp cả trận thành một dãy byte, `ServerMatch` gửi dãy byte đó đi. `MatchClient` ở máy người chơi giữ tối đa 12 bản, đưa lại cho `MatchSim` ở máy mình tự đọc và dựng lại trận.',
    keys: ['Originator `MatchSim`, Memento là dãy byte, Caretaker `MatchClient`', 'Khác Command: cất tình trạng, không cất việc đã làm', 'Đọc phải đúng thứ tự đã ghi, sai thì không báo lỗi'],
    admit: 'Biến thể: không có class Memento, chụp ở server nhưng dựng lại ở máy khác, để đồng bộ chứ không để hoàn tác.',
    trap: '“Tài liệu thiết kế của nhóm ghi không dùng Memento?” → Câu đó nói về lưu tiến trình trên máy người chơi. Báo cáo nói về trận đấu qua mạng, là chuyện khác, và ghi rõ là biến thể.',
  },
};
