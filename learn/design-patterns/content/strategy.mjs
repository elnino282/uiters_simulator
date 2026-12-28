const G = 'game/scripts/net/';
const SG = G + 'score_games/';

export default {
  id: 'strategy',
  name: 'Strategy',
  group: 'Behavioral',
  level: 'Đã áp dụng',
  report: '7.2.1',
  where: 'Luật chấm điểm từng minigame ở server',
  allow: ['week_adds_up'],
  one: 'Mỗi cách làm là một class riêng, tất cả theo chung một interface. Context giữ một cách và nhờ nó làm giúp, nên đổi cách được lúc chạy.',
  ask: 'Cùng một việc, có nhiều cách làm. Ai giữ các cách làm đó?',

  snippets: {
    base: { file: SG + 'score_game.gd', start: 40, end: 48, has: 'The summary the server saves', title: 'ScoreGame: phương thức chung có sẵn giá trị mặc định' },
    register: { file: G + 'server_scores.gd', start: 90, end: 92, has: 'for game: ScoreGame in', title: 'ServerScores._init(): đăng ký các luật vào từ điển' },
    check: { file: G + 'server_scores.gd', start: 202, end: 217, has: 'func _check', title: 'ServerScores._check(): hỏi luật, không hỏi tên trò' },
    recountCall: { file: G + 'server_scores.gd', start: 135, end: 139, has: 'if refusal == Refusal.NONE', title: 'finish_round(): cho trò chơi tự đếm lại' },
    shootout: { file: SG + 'shootout_score_game.gd', start: 43, end: 59, has: 'func recount', title: 'ShootoutScoreGame: server phát lại từng cú ném' },
    npcCheck: { file: SG + 'npc_match_score_game.gd', start: 61, end: 81, has: 'func is_possible', title: 'NpcMatchScoreGame: is_possible() gọi winner_fits()' },
    pool: { file: SG + 'pool_score_game.gd', start: 25, end: 38, has: 'Any winner the score allows', title: 'PoolScoreGame: chỉ ghi đè phần khác' },
    rows: { file: G + 'server_scores.gd', start: 267, end: 275, has: 'func _rows', title: 'ServerScores._rows(): nhánh riêng còn sót lại' },
  },

  stage1: {
    problem: {
      story: 'Một quán cà phê tính tiền theo ba cách: khách thường, thành viên, giờ vàng. Nhân viên viết hết vào một hàm `total()` với ba nhánh `if`. Tháng sau thêm voucher, rồi thêm sinh viên. Mỗi lần thêm là một lần mở lại hàm đang chạy tốt.',
      pains: [
        'Thêm cách tính mới phải sửa hàm cũ, dễ làm hỏng các cách đang đúng.',
        'Không kiểm thử riêng được từng cách tính.',
        'Thử cách khác: mỗi loại khách là một class con của `Order`. Vẫn vướng: đơn đã tạo là đơn thành viên thì mãi là đơn thành viên. Đến giờ vàng không đổi cách tính được.',
      ],
      before: `class Order {
  String type; int sum;

  int total() {
    if (type.equals("member")) return sum * 90 / 100;
    if (type.equals("happyHour")) return sum / 2;
    // thêm voucher? lại mở hàm này ra sửa
    return sum;
  }
}`,
    },
    idea: [
      'Tìm phần **hay thay đổi**: công thức tính tiền.',
      'Kéo nó ra khỏi `Order`, đặt sau một interface chung `PriceRule`.',
      'Mỗi công thức là một class cài đặt interface đó.',
      '`Order` giữ một `PriceRule` và **ủy quyền** (delegate): “tính giúp tôi”, không cần biết đang dùng công thức nào.',
    ],
    analogy: {
      text: 'Ứng dụng bản đồ: cùng điểm đi và điểm đến, bạn chọn xe máy, xe buýt hoặc đi bộ. Màn hình bản đồ không đổi, chỉ thuật toán tìm đường được thay.',
      map: [['Ứng dụng bản đồ', 'Context'], ['Quy định chung: nhận điểm đi và điểm đến, trả ra đường đi', 'interface Strategy'], ['Cách tìm đường cho xe buýt', 'ConcreteStrategy'], ['Bạn, người bấm chọn', 'Client']],
    },
    after: `interface PriceRule { int apply(int sum); }

class MemberPrice implements PriceRule {
  public int apply(int sum) { return sum * 90 / 100; }
}
class HappyHourPrice implements PriceRule {
  public int apply(int sum) { return sum / 2; }
}

class Order {                       // Context
  private PriceRule rule; int sum;
  Order(PriceRule rule, int sum) {
    this.rule = rule; this.sum = sum;
  }
  void setRule(PriceRule r) { rule = r; }   // đổi lúc chạy
  int total() { return rule.apply(sum); }   // ủy quyền
}`,
    afterNote: 'Thêm voucher là thêm class `VoucherPrice`. `Order` không đổi một dòng.',
    uml: {
      nodes: [
        { id: 'ctx', kind: 'class', role: 'Context', name: 'Order', members: ['- rule: PriceRule', '+ setRule(r)', '+ total()'], x: 0, y: 0, tip: 'Giữ một tham chiếu tới Strategy và ủy quyền việc tính cho nó. Không biết class cụ thể nào đang chạy.' },
        { id: 'st', kind: 'interface', role: 'Strategy', name: 'PriceRule', members: ['+ apply(sum): int'], x: 2, y: 0, tip: 'Kiểu chung của mọi cách tính. Sách gọi mỗi cách tính là một thuật toán. Order chỉ biết tới kiểu này.' },
        { id: 'a', kind: 'class', role: 'ConcreteStrategy', name: 'MemberPrice', members: ['+ apply(sum): int'], x: 1, y: 1, tip: 'Một cách tính (thuật toán) hoàn chỉnh. Nó không biết gì về các cách tính khác.' },
        { id: 'b', kind: 'class', role: 'ConcreteStrategy', name: 'HappyHourPrice', members: ['+ apply(sum): int'], x: 3, y: 1, tip: 'Thay thế được cho MemberPrice vì cùng interface.' },
      ],
      edges: [
        { from: 'ctx', to: 'st', kind: 'aggregate', label: 'has-a', tip: 'Order “có một” PriceRule (HAS-A), không phải “là một” PriceRule. Hình thoi rỗng vì luật được đưa từ ngoài vào và thay được lúc chạy.' },
        { from: 'a', to: 'st', kind: 'realize', label: '', tip: 'Cài đặt interface, nên Context gọi được qua kiểu chung (đa hình).' },
        { from: 'b', to: 'st', kind: 'realize', label: '', tip: 'Cài đặt interface.' },
      ],
    },
    seq: {
      title: 'Tính tiền rồi đổi luật lúc chạy',
      actors: [{ id: 'cl', name: 'Client' }, { id: 'o', name: 'Order' }, { id: 'm', name: 'MemberPrice' }, { id: 'h', name: 'HappyHourPrice' }],
      steps: [
        { from: 'cl', to: 'o', msg: 'new Order(memberPrice, 100)', text: 'Client là đoạn code trong `main`. Nó chọn một cách tính (thuật toán) rồi đưa vào Order. Trong Strategy, người chọn thường ở bên ngoài.' },
        { from: 'cl', to: 'o', msg: 'total()', text: 'Client chỉ nói chuyện với Order.' },
        { from: 'o', to: 'm', msg: 'apply(100)', text: 'Order không tự tính mà ủy quyền cho luật đang giữ.' },
        { from: 'm', to: 'o', msg: '90', ret: true, text: 'Luật trả kết quả, Order trả lại cho Client.' },
        { from: 'cl', to: 'o', msg: 'setRule(happyHour)', text: 'Đến giờ vàng: thay đối tượng luật, không sửa Order.' },
        { from: 'o', to: 'h', msg: 'apply(100)', text: 'Vẫn đúng dòng code cũ trong total(), nhưng class khác chạy. Đó là đa hình.' },
      ],
    },
    principles: [
      ['Tách phần thay đổi', 'Công thức hay đổi nằm riêng, quy trình ổn định ở lại Context.'],
      ['Program to an interface', 'Context chỉ biết `PriceRule`, không biết class cụ thể (gần với DIP).'],
      ['Composition over inheritance', 'Thuật toán được “cắm vào” thay vì thừa hưởng từ class cha.'],
      ['Open/Closed', 'Thêm thuật toán bằng class mới, không sửa Context.'],
    ],
    pros: ['Đổi thuật toán lúc chạy.', 'Bỏ chuỗi `if/switch` theo loại.', 'Kiểm thử từng thuật toán riêng.'],
    cons: ['Nhiều class nhỏ hơn.', 'Người chọn phải hiểu các strategy khác nhau chỗ nào.', 'Mọi strategy phải chịu chung một interface, dù có cái không dùng hết tham số.'],
    avoid: 'Chỉ có hai cách làm và gần như không đổi: một câu `if` rõ ràng hơn.',
    recall: [
      ['Ba vai trò chính của Strategy là gì, ai giữ ai?', 'Context giữ một Strategy. Strategy là interface chung. Mỗi ConcreteStrategy là một cách làm theo interface đó.'],
      ['Quán thêm giá sinh viên. Phải viết gì, chỗ nào giữ nguyên?', 'Viết thêm một class cho giá sinh viên. `Order` và các class giá cũ giữ nguyên.'],
    ],
    feynman: {
      q: 'Giải thích Strategy cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng chuyện tính tiền ở quán). Nói rõ: cái gì cố định, cái gì thay được, ai chọn.',
      points: [
        { id: 'fix', label: 'Có phần cố định, không phải sửa', w: 3, any: ['cố định', 'giữ nguyên', 'không đổi', 'không thay đổi', 'không cần sửa', 'không phải sửa', 'vẫn vậy', 'như cũ'], hint: 'Phần nào của ví dụ đứng yên khi đổi cách làm?' },
        { id: 'swap', label: 'Có nhiều cách làm thay thế được cho nhau', w: 4, any: ['nhiều cách', 'nhiều chế độ', 'nhiều kiểu', 'nhiều loại', 'thay thế', 'thay được', 'đổi cách', 'đổi sang', 'cách khác', 'thay đổi cách', 'hoán đổi', 'đổi qua', 'tùy chọn', 'lựa chọn'], hint: 'Kể ít nhất hai cách làm cùng cho ra một loại kết quả.' },
        { id: 'who', label: 'Nói ai chọn cách làm', w: 3, any: ['chọn', 'người dùng', 'khách', 'quyết định', 'client', 'mình muốn'], hint: 'Ai bấm nút chọn cách làm?' },
      ],
      model: 'Máy ảnh có nhiều chế độ chụp: chân dung, ban đêm, thể thao. Nút chụp và ống kính giữ nguyên, chỉ cách xử lý ảnh thay đổi. Tôi chọn chế độ, máy gọi đúng cách xử lý đó. Muốn thêm chế độ mới thì cài thêm, không phải chế lại máy.',
    },
    cite: [
      { hf: 9, key: 'take the parts that vary', note: 'nguyên tắc tách phần thay đổi' },
      { hf: 11, key: 'Program to an interface', note: 'lập trình theo interface' },
      { hf: 23, key: 'Favor composition over inheritance', note: 'composition hơn kế thừa' },
      { hf: 24, key: 'family of algorithms', note: 'định nghĩa Strategy' },
      { hf: 411, key: 'differ in their intent', note: 'Strategy và State khác ý định' },
      { hf: 308, key: 'outline of an algorithm', note: 'so với Template Method' },
    ],
  },

  stage2: {
    image: { file: 'shootout.webp', alt: 'Màn hình kết quả Ném bóng trong game sau khi server chấm và xếp hạng', cap: 'Kết quả một lượt Ném bóng. Điểm được lưu là do máy chủ tự đếm, không phải số do máy người chơi báo lên.' },
    feature: 'Chơi xong một lượt minigame, client gửi bản tóm tắt lên server. Server phải xét lượt đó có hợp lệ không, đáng bao nhiêu điểm, có thưởng gì, rồi mới lưu. Mỗi trò một luật: Ném bóng phát lại từng cú ném, piano đối chiếu số nốt, trận đấu với máy xét tỉ số.',
    why: 'Quy trình chấm giống nhau (kiểm tra → đếm lại → lưu → xếp hạng), chỉ **luật** khác nhau. Đúng dạng “một việc, nhiều cách làm” nên luật được tách thành họ class `ScoreGame`, còn `ServerScores` giữ quy trình.',
    roles: [
      { role: 'Context', cls: 'ServerScores', file: G + 'server_scores.gd', duty: 'Mở lượt, kiểm tra, lưu điểm, trả kết quả. Giữ từ điển `games`: mã trò → luật.' },
      { role: 'Strategy', cls: 'ScoreGame', file: SG + 'score_game.gd', duty: 'Kiểu chung của mọi luật chấm. Có `is_possible()` (kết quả này có thể xảy ra không), `recount()` (đếm lại), `score()` (tính điểm). Phương thức nào cũng có sẵn bản mặc định.' },
      { role: 'ConcreteStrategy', cls: 'ShootoutScoreGame', file: SG + 'shootout_score_game.gd', duty: 'Ném bóng: server phát lại các cú ném để tự đếm điểm.' },
      { role: 'ConcreteStrategy', cls: 'NpcMatchScoreGame', file: SG + 'npc_match_score_game.gd', duty: 'Trận với máy: xét tỉ số và người thắng. Bóng rổ, bóng đá dùng chung, khác tham số.' },
      { role: 'ConcreteStrategy (kế thừa tiếp)', cls: 'PoolScoreGame', file: SG + 'pool_score_game.gd', duty: 'Bida: dùng lại luật trận với máy, ghi đè chỗ khác.' },
    ],
    uml: {
      nodes: [
        { id: 'ctx', kind: 'class', role: 'Context', name: 'ServerScores', file: G + 'server_scores.gd', members: ['+ games', '+ open_round()', '+ finish_round()', '- _check()'], x: 0, y: 0, tip: 'Giữ quy trình chung. Nó chọn luật theo mã trò client gửi, rồi chỉ gọi qua kiểu ScoreGame.' },
        { id: 'st', kind: 'abstract', role: 'Strategy', name: 'ScoreGame', file: SG + 'score_game.gd', members: ['+ is_possible()', '+ recount()', '+ score()', '+ rewards()'], x: 2, y: 0, tip: 'GDScript không có từ khóa interface, nên class cha với thân mặc định đóng vai interface. Mặc định của is_possible() là false: quên cài thì mọi lượt bị từ chối, an toàn hơn là nhận bừa.' },
        { id: 'sh', kind: 'class', role: 'ConcreteStrategy', name: 'ShootoutScoreGame', file: SG + 'shootout_score_game.gd', members: ['+ recount()', '+ score()', '+ rewards()'], x: 1, y: 1, tip: 'recount() phát lại từng cú ném nên không tin số điểm client khai.' },
        { id: 'pi', kind: 'class', role: 'ConcreteStrategy', name: 'PianoScoreGame', file: SG + 'piano_score_game.gd', members: ['+ fits_play()', '+ score()'], x: 2, y: 1, tip: 'Đối chiếu số nốt trúng với các nốt server đã nhận trong lúc chơi.' },
        { id: 'np', kind: 'class', role: 'ConcreteStrategy', name: 'NpcMatchScoreGame', file: SG + 'npc_match_score_game.gd', members: ['+ is_possible()', '+ winner_fits()', '+ score()'], x: 3, y: 1, tip: 'Một class, hai đối tượng: basketball() và football() khác nhau ở tham số khởi tạo.' },
        { id: 'po', kind: 'class', role: 'ConcreteStrategy', name: 'PoolScoreGame', file: SG + 'pool_score_game.gd', members: ['+ is_at()', '+ winner_fits()'], x: 3, y: 2, tip: 'Bida có luật thua khi phạm lỗi bi số 8, nên bên ít điểm vẫn có thể thắng: winner_fits() phải khác.' },
      ],
      edges: [
        { from: 'ctx', to: 'st', kind: 'compose', label: 'games', tip: 'Hình thoi đặc: ServerScores tự tạo các luật rồi cất vào từ điển `games`. Một Context giữ nhiều strategy và tra theo mã trò.' },
        { from: 'sh', to: 'st', kind: 'inherit', label: '', tip: 'extends ScoreGame' },
        { from: 'pi', to: 'st', kind: 'inherit', label: '', tip: 'extends ScoreGame' },
        { from: 'np', to: 'st', kind: 'inherit', label: '', tip: 'extends ScoreGame' },
        { from: 'po', to: 'np', kind: 'inherit', label: '', tip: 'extends NpcMatchScoreGame, dùng lại phần xét tỉ số' },
      ],
    },
    seq: {
      title: 'Server chấm một lượt Ném bóng',
      actors: [{ id: 'l', name: 'NetLobby' }, { id: 's', name: 'ServerScores' }, { id: 'g', name: 'ShootoutScoreGame' }, { id: 'a', name: 'AccountStore' }],
      steps: [
        { from: 'l', to: 's', msg: 'finish_round(peer, game, json)', text: 'Client gửi bản tóm tắt qua mạng. NetLobby phát signal, ServerScores nhận.' },
        { from: 's', to: 's', msg: '_check()', text: 'Kiểm tra theo khung chung: đã đăng nhập, có lượt đang mở, thời gian hợp lý. Riêng thời gian tối thiểu đã phải hỏi luật qua `min_seconds()`.', code: { s: 'check', a: 202, b: 214 } },
        { from: 's', to: 'g', msg: 'is_possible() / fits_play()', text: 'Đến phần riêng của trò thì hỏi luật. Dòng này giống hệt nhau cho mọi minigame.', code: { s: 'check', a: 215, b: 216 } },
        { from: 's', to: 'g', msg: 'recount(summary, …)', text: 'Trò nào tự đếm lại được thì trả bản đếm của server.', code: { s: 'recountCall', a: 135, b: 139 } },
        { from: 'g', to: 'g', msg: 'ShootoutRules.replay()', text: 'Phát lại từng cú ném theo đồng hồ của server. Bản ghi vô lý trả về {} và bị từ chối.', code: { s: 'shootout', a: 43, b: 47 } },
        { from: 's', to: 'g', msg: 'score(summary)', text: 'ServerScores không biết công thức, chỉ nhận một số nguyên.', code: { s: 'shootout', a: 58, b: 59 } },
        { from: 's', to: 'a', msg: 'add_score(…)', text: 'Lưu vào SQLite, so kỷ lục, xét rewards() rồi gửi kết quả về client.' },
      ],
    },
    walk: [
      { s: 'register', text: 'Nơi **tạo và đăng ký** các class cụ thể. Sau vòng lặp này, các bước chấm chung chỉ gọi qua kiểu `ScoreGame`. Chúng không cần biết đang chấm trò nào.', notes: [{ line: 91, has: 'NpcMatchScoreGame.football()', t: 'Cùng class với bóng rổ, khác tham số: không cần thêm class khi chỉ khác dữ liệu.' }] },
      { s: 'base', text: 'Class cha có thân mặc định nên lớp con chỉ viết phần khác. `recount()` mặc định tin client; Ném bóng ghi đè để không tin.', notes: [] },
      { s: 'pool', text: '`PoolScoreGame` gọi `super()` rồi thêm điều kiện của bida.', notes: [{ line: 33, has: 'super(summary, variant)', t: 'Dùng lại toàn bộ kiểm tra của trận với máy.' }] },
    ],
    benefits: [
      'Thêm trò mới chủ yếu là viết một class con và thêm một phần tử vào danh sách trong `_init()`.',
      'Các trò do client chơi dùng chung phần kiểm tra thời gian, lưu điểm và trả kết quả. Riêng Lớp học do server tự chấm, lưu qua `record_server_round()`.',
      'Luật kiểm thử được riêng, không cần dựng server.',
    ],
    without: 'Không có Strategy, `_check()` và `finish_round()` phải `match game:` ở từng bước: vị trí, thời gian tối thiểu, tính hợp lệ, đếm lại, điểm, phần thưởng. Bảy trò do client chơi, mỗi trò ba đến sáu bước có luật riêng, là khoảng ba mươi nhánh nằm rải trong một file. Sửa luật bida có thể làm hỏng piano.',
    withoutCode: `# Phác họa, KHÔNG có trong game
func finish_round(peer_id, game, summary):
	match game:
		"shootout": points = replay(summary.throws)
		"piano": points = count_notes(summary)
		"pool_npc": points = summary.score[summary.my_team]
		# … và lặp lại match này cho is_at, min_seconds, rewards`,
    limits: [
      'Vẫn phải sửa `_init()` để đăng ký trò mới, nên Open/Closed chưa trọn vẹn.',
      '`_rows()` còn một nhánh riêng cho Lớp học, `notes_heard()` còn gọi thẳng `PianoScoreGame`.',
      '`ScoreGame` là class cha có thân mặc định, không phải interface thuần: quên ghi đè sẽ không báo lỗi biên dịch.',
    ],
    drift: [
      { t: 'Báo cáo nói `_rows()` còn nhánh riêng cho Lớp học: vẫn đúng. Nhưng phương thức `week_adds_up()` từng có trong `ScoreGame` ở commit của báo cáo nay đã bị xóa.', s: 'rows' },
      { t: 'Báo cáo trích `recount()` ở dòng 43–47 và `score()` ở dòng 53–57. Nay `recount()` vẫn bắt đầu ở dòng 43, còn `score()` ở dòng 58 vì có thêm kiểm tra kiểu dữ liệu.', s: 'shootout' },
    ],
    recall: [
      ['Trong game, Strategy dùng để làm gì?', 'Để server chấm điểm: mỗi minigame có một luật chấm riêng, `ServerScores` lấy đúng luật của trò đó ra dùng.'],
      ['`ServerScores` chọn luật bằng cách nào?', 'Đưa mã trò vào bảng tra `games` là lấy ra đúng luật, không cần `if` theo tên trò.'],
    ],
    cite: [{ rp: '7.2.1', note: 'Strategy trong đồ án' }, { s: 'register' }, { s: 'check' }, { s: 'shootout' }],
  },

  quiz: [
    { id: 'str-q1', stage: 1, level: 1, core: true, q: 'Dấu hiệu nào cho thấy nên nghĩ tới Strategy?', options: [
      { t: 'Một chuỗi `if/switch` chọn giữa nhiều cách làm cùng một việc, và cách làm hay được thêm mới', ok: true, why: 'Đúng: một việc, nhiều cách làm, và hay có thêm cách mới.' },
      { t: 'Một đối tượng thay đổi và nhiều đối tượng khác cần được báo tin ngay khi điều đó xảy ra', why: 'Đó là quan hệ một–nhiều, thuộc Observer.' },
      { t: 'Một đối tượng có quá nhiều tham số khởi tạo và phải được dựng qua nhiều bước', why: 'Đó là bài toán tạo đối tượng, thuộc Builder.' },
      { t: 'Một hệ thống con có quá nhiều class và bên ngoài chỉ cần vài thao tác đơn giản', why: 'Đó là Facade.' } ] },
    { id: 'str-q2', stage: 1, level: 1, core: true, q: 'Trong Strategy, Context dùng cách làm đã chọn như thế nào?', options: [
      { t: 'Kế thừa class của cách làm đó rồi viết lại từng bước', why: 'Đó là cách của Template Method (IS-A).' },
      { t: 'Giữ nó trong một biến kiểu interface rồi nhờ nó làm', ok: true, why: 'Đúng. Giữ một object bên trong gọi là HAS-A, nhờ nó làm gọi là ủy quyền. Đổi object là đổi cách làm, ngay lúc chạy.' },
      { t: 'Đăng ký để được cách làm đó báo tin khi có thay đổi', why: 'Đó là Observer.' },
      { t: 'Tự hỏi tên cách làm bằng `if` rồi gọi hàm tương ứng', why: 'Đây chính là chuỗi `if` mà Strategy muốn bỏ.' } ] },
    { id: 'str-q3', stage: 1, level: 2, core: true, q: 'Strategy và State có sơ đồ lớp gần như giống nhau. Điểm phân biệt đúng nhất là gì?', options: [
      { t: 'Strategy dùng interface, còn State dùng class trừu tượng', why: 'Cả hai đều dùng được cả hai kiểu; đây không phải khác biệt bản chất.' },
      { t: 'State có ít class hơn vì các trạng thái nằm trong enum', why: 'GoF State chuẩn cần một class cho mỗi trạng thái. Enum là biến thể.' },
      { t: 'Strategy do bên ngoài chọn; State có luật chuyển giữa các trạng thái', ok: true, why: 'Đúng: khác ở ý định. Luật chuyển của State do Context hoặc chính trạng thái giữ.' },
      { t: 'Strategy không đổi được lúc chạy, còn State thì đổi được', why: 'Strategy đổi được lúc chạy nhờ composition.' } ] },
    { id: 'str-q11', stage: 2, level: 1, core: true, q: 'Vì sao phần chấm điểm minigame hợp với Strategy?', options: [
      { t: 'Vì có nhiều phần của game cần biết ngay khi điểm thay đổi', why: 'Báo tin cho nhiều nơi là việc của Observer.' },
      { t: 'Vì điểm phải được lưu lại để sau này quay về như cũ', why: 'Lưu để quay lại là việc của Memento.' },
      { t: 'Vì mỗi trò chấm một kiểu và có thể còn thêm trò mới', ok: true, why: 'Đúng: một việc là “chấm điểm”, có nhiều cách làm, và cách làm hay được thêm.' },
      { t: 'Vì chỉ có một trò chơi và luật chấm không bao giờ đổi', why: 'Nếu vậy thì một hàm là đủ, không cần pattern.' } ] },
    { id: 'str-q5', stage: 2, level: 1, core: true, q: 'Trong game, class nào đóng vai Context?', options: [
      { t: '`ScoreGame`', why: 'Đây là Strategy, kiểu chung của các luật.' },
      { t: '`ShootoutScoreGame`', why: 'Đây là một ConcreteStrategy.' },
      { t: '`AccountStore`', why: 'Class này lưu dữ liệu xuống SQLite, không nằm trong cấu trúc Strategy.' },
      { t: '`ServerScores`', ok: true, why: 'Đúng: giữ các luật trong bảng tra `games` và nhờ đúng luật chấm giúp.' } ] },
    { id: 'str-q6', stage: 2, level: 2, s: 'check', q: 'Đọc đoạn code. Dòng nào thể hiện việc ủy quyền cho Strategy?', options: [
      { t: '`rules.is_possible(…)` và `rules.fits_play(…)`', ok: true, why: 'Đúng: Context gọi qua kiểu `ScoreGame`, class cụ thể nào chạy là do đa hình.' },
      { t: '`login.is_logged_in(peer_id)`', why: 'Đây là kiểm tra chung cho mọi trò, không phải phần thay đổi.' },
      { t: '`elapsed > MAX_ROUND_SECONDS`', why: 'Hằng số chung của Context, không đổi theo trò.' },
      { t: '`_round_of(peer_id)`', why: 'Hàm nội bộ của Context để tìm lượt đang mở.' } ] },
    { id: 'str-q7', stage: 2, level: 2, s: 'shootout', q: 'Client của Ném bóng sửa `points` thành 9999 rồi gửi lên, giữ nguyên các cú ném thật. Chuyện gì xảy ra?', options: [
      { t: 'Server lưu 9999 vì `score()` đọc `summary.points`', why: 'Đúng là `score()` đọc `points`, nhưng của bản tóm tắt đã được `recount()` thay bằng số server đếm.' },
      { t: 'Server lưu số điểm nó tự đếm và ghi một dòng log vì hai bên khác nhau', ok: true, why: 'Đúng: `recount()` phát lại các cú ném và trả `counted`; phần `differ` ghi log chênh lệch.' },
      { t: 'Server từ chối lượt chơi vì số điểm không khớp', why: 'Lượt chỉ bị từ chối khi `counted` rỗng, tức các cú ném vô lý. Ở đây cú ném là thật.' },
      { t: 'Server khóa tài khoản vì phát hiện gian lận', why: 'Đoạn code không có xử lý này.' } ] },
    { id: 'str-q8', stage: 2, level: 2, s: 'register', q: 'Muốn thêm trò “Đá cầu” chấm theo luật riêng, tối thiểu phải làm gì ở phần chấm điểm?', options: [
      { t: 'Thêm một nhánh `match` vào `_check()` và `finish_round()`', why: 'Đó là cách làm khi không có Strategy.' },
      { t: 'Chỉ viết class mới, không đụng file nào khác', why: 'Gần đúng, nhưng vẫn phải đăng ký, nếu không `games` không có mã trò này.' },
      { t: 'Viết class con của `ScoreGame` và thêm một phần tử vào danh sách trong `_init()`', ok: true, why: 'Đúng: thêm một class và một chỗ đăng ký. Vẫn phải sửa `_init()`, nên Open/Closed ở đây chưa trọn vẹn.' },
      { t: 'Sửa `ScoreGame` để thêm luật đá cầu', why: 'Sửa kiểu chung ảnh hưởng mọi trò, trái mục đích của pattern.' } ] },
    { id: 'str-q9', stage: 2, level: 3, s: 'npcCheck', q: '`is_possible()` gọi `winner_fits()`, còn `PoolScoreGame` ghi đè `winner_fits()`. Quan hệ này giống pattern nào?', options: [
      { t: 'Template Method nằm bên trong một ConcreteStrategy', ok: true, why: 'Đúng: class cha giữ khung kiểm tra, class con thay một bước. Hai pattern phối hợp được với nhau.' },
      { t: 'State, vì kết quả thắng thua là trạng thái của trận', why: 'Không có đối tượng trạng thái nào được đổi ở đây.' },
      { t: 'Observer, vì class con được báo khi có người thắng', why: 'Không có đăng ký hay phát thông báo.' },
      { t: 'Vẫn chỉ là Strategy, vì mọi việc ghi đè đều là Strategy', why: 'Ghi đè một bước của class cha là kế thừa, không phải thay đối tượng qua composition.' } ] },
    { id: 'str-q10', stage: 2, level: 3, s: 'rows', q: 'Nhánh `if` trong `_rows()` nói lên điều gì về thiết kế hiện tại?', options: [
      { t: 'Nó chứng tỏ game không dùng Strategy', why: 'Một ngoại lệ không xóa cấu trúc: phần chấm vẫn đi qua `ScoreGame`.' },
      { t: 'Đây là lỗi, bảng xếp hạng Lớp học sẽ hiện sai', why: 'Code chạy đúng; vấn đề là chỗ đặt logic.' },
      { t: 'Nhánh này bắt buộc vì GDScript không có interface', why: 'Có thể đưa thành một phương thức của `ScoreGame` để `ClassroomScoreGame` ghi đè.' },
      { t: 'Context vẫn biết về một trò cụ thể, nên chưa hoàn toàn đóng với thay đổi', ok: true, why: 'Đúng: nên chủ động nêu điểm này khi được hỏi về hạn chế.' } ] },
  ],

  cards: [
    { id: 'str-c1', stage: 1, f: 'Strategy giải quyết bài toán gì?', b: 'Có nhiều cách làm cùng một việc và cách làm hay đổi. Tách mỗi cách thành một class riêng, theo chung một interface, để thay cho nhau.' },
    { id: 'str-c2', stage: 1, f: 'Strategy có ba vai trò nào?', b: '**Context**: giữ một cách làm và nhờ nó làm. **Strategy**: quy định chung (interface). **ConcreteStrategy**: từng cách làm cụ thể.' },
    { id: 'str-c3', stage: 1, f: 'Strategy hay State: câu hỏi phân biệt nhanh?', b: 'Có luật “đang ở A thì được sang B” không? Có là State. Strategy thì không có luật đó, bên ngoài chọn một cách làm.' },
    { id: 'str-c4', stage: 1, f: 'Strategy hay Template Method?', b: 'Strategy: giữ một object và nhờ nó làm, thay trọn cách làm, đổi được lúc chạy. Template Method: kế thừa, class con thay vài bước, thứ tự cố định.' },
    { id: 'str-c5', stage: 2, f: 'Strategy nằm ở đâu trong game?', b: '`ServerScores` (Context), `ScoreGame` (Strategy), các luật như `ShootoutScoreGame`, `PianoScoreGame`, `NpcMatchScoreGame` (ConcreteStrategy).' },
    { id: 'str-c6', stage: 2, f: 'Bước `recount()` (đếm lại) dùng để làm gì?', b: 'Để server tự đếm lại kết quả. Mặc định giữ nguyên số máy người chơi gửi. Riêng Ném bóng đếm lại từng cú ném nên không tin số đó.' },
    { id: 'str-c7', stage: 2, f: 'Vì sao bóng rổ và bóng đá với máy dùng chung một class?', b: 'Luật giống nhau, chỉ khác sân và thời lượng, nên khác **tham số** của `NpcMatchScoreGame`, không cần class mới.' },
    { id: 'str-c8', stage: 2, f: 'Hai điểm Strategy trong game chưa trọn vẹn?', b: 'Thêm trò vẫn phải sửa một chỗ trong `ServerScores` để đăng ký. Ở đó còn vài câu `if` riêng cho Lớp học (`_rows()`) và piano (`notes_heard()`).' },
  ],

  viva: [
    { id: 'str-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Strategy pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'prob', label: 'Vấn đề: nhiều cách làm cho một việc, hay thay đổi', w: 3, any: ['nhiều cách', 'nhiều thuật toán', 'họ thuật toán', 'if else', 'if/else', 'switch', 'nhiều luật', 'hay thay đổi', 'hay đổi', 'nhiều kiểu', 'mấy kiểu', 'mấy cách', 'nhiều công thức', 'thêm if', 'đầy if', 'câu if', 'if lồng', 'rẽ nhánh', 'biến thể', 'nhiều phương án', 'kiểu này + kiểu kia', 'thường xuyên thay đổi', 'thay đổi thường xuyên', 'nhiều nhánh', 'ba nhánh', 'mấy nhánh', 'thêm loại', 'nhiều loại', 'sửa hoài', 'mỗi cách', 'từng cách', 'mỗi kiểu', 'đống if', 'chuỗi if', 'cái thay đổi', 'phần thay đổi', 'phải sửa liên tục', 'sửa đi sửa lại'], hint: 'Trước khi có Strategy, code thường trông như thế nào?' },
        { id: 'enc', label: 'Mỗi cách làm là một class riêng, theo chung một interface', w: 4, any: ['interface chung', 'giao diện chung', 'cùng interface', 'cùng một interface', 'class riêng', 'lớp riêng', 'tách + class', 'tách + lớp', 'kiểu chung', 'đóng gói + interface', 'chung một interface', 'implement + interface', 'interface + mỗi', 'mỗi + class', 'mỗi + lớp', 'từng + class', 'từng + lớp', 'thành những class', 'thành các class', 'thành các lớp', 'qua interface', 'class + interface', 'lớp + interface'], hint: 'Mỗi cách làm được đặt ở đâu? Chúng theo chung cái gì?' },
        { id: 'del', label: 'Context giữ một cách làm và nhờ nó làm (ủy quyền), đổi được lúc chạy', w: 3, any: ['ủy quyền', 'delegate', 'thay thế', 'lúc chạy', 'runtime', 'composition', 'has-a', 'giữ một + strategy', 'context giữ', 'hoán đổi', 'context cầm', 'context có một', 'giữ một object', 'field kiểu', 'gọi trên field', 'đang chạy vẫn đổi', 'set + khác', 'nhờ nó làm', 'tham chiếu', 'đối tượng khác', 'object khác', 'đang chạy', 'giao việc', 'giao cho', 'đẩy việc', 'chuyển việc', 'thuộc tính', 'gán lại', 'gán cái khác', 'nhờ nó', 'nhờ object', 'nhờ thẻ', 'giữ một cách', 'giữ một cái', 'gắn cách', 'cắm thẻ', 'đổi thẻ', 'thay thẻ', 'khe cắm'], hint: 'Quầy làm gì với tấm thẻ đang cắm?' },
      ],
      wrong: [{ any: ['context kế thừa strategy', 'kế thừa từ context', 'trong đó context kế thừa', 'context kế thừa thuật toán', 'context kế thừa interface', 'context extends strategy'], fix: 'Context không kế thừa Strategy. Nó **giữ** một Strategy (HAS-A) rồi ủy quyền.' },
        { any: ['mỗi trạng thái', 'phụ thuộc trạng thái', 'tùy trạng thái', 'nhiều trạng thái', 'trạng thái hiện tại'], fix: 'Đó là State. Strategy là nhiều cách làm cho một việc, bên ngoài chọn một cách.' },
        { any: ['chuyển sang trạng thái', 'thì tự chuyển', 'rồi tự chuyển', 'nó tự chuyển', 'sang trạng thái kia', 'sang trạng thái khác'], fix: 'Các cách làm của Strategy không tự chuyển sang nhau. Có luật chuyển là State.' }],
      model: 'Strategy dùng khi một việc có nhiều cách làm và hay có thêm cách mới. Nếu viết chung một chỗ thì thành một chuỗi if dài, sửa cách này dễ hỏng cách kia. Strategy đặt mỗi cách vào một class riêng, tất cả theo chung một interface. Context giữ một cách làm và nhờ nó làm giúp, gọi là ủy quyền. Muốn đổi thì đưa cho Context một object khác, đổi được ngay lúc chạy. Thêm cách mới là viết thêm class, không sửa Context.',
      memo: 'Một việc, nhiều cách: tách cách làm, giữ người gọi.',
      follow: [
        { miss: 'del', q: 'Vậy Context gọi thuật toán bằng cách nào, và vì sao đổi được lúc chạy?', points: [
          { id: 'ref', label: 'Giữ tham chiếu kiểu interface', w: 5, any: ['tham chiếu', 'thuộc tính', 'has-a', 'composition', 'context giữ', 'giữ một', 'giữ strategy', 'field', 'trỏ tới', 'cầm một', 'một biến', 'biến kiểu', 'biến strategy', 'có biến', 'có một object', 'có một đối tượng', 'có một strategy'], hint: 'Context có gì bên trong?' },
          { id: 'poly', label: 'Gọi qua đa hình nên thay đối tượng là đổi hành vi', w: 5, any: ['đa hình', 'polymorphism', 'thay đối tượng', 'setter', 'ủy quyền', 'đổi đối tượng', 'set object', 'object thật', 'truyền vào + khác', 'set + khác', 'gán đối tượng', 'gán object', 'gán strategy', 'gán cái khác', 'gán class khác', 'thay object', 'thay strategy', 'thay bằng', 'thay cái khác', 'đối tượng khác', 'object khác', 'strategy khác'], hint: 'Điều gì xảy ra khi gán đối tượng khác vào biến đó?' } ],
          model: 'Context giữ một tham chiếu kiểu interface và gọi phương thức qua tham chiếu đó. Nhờ đa hình, chỉ cần gán đối tượng khác vào là hành vi đổi, dòng gọi không đổi.' },
        { q: 'Nếu chỉ có hai cách làm và gần như không bao giờ đổi, em có dùng Strategy không?', points: [
          { id: 'no', label: 'Không nên, một câu if đủ rõ', w: 5, any: ['không nên', 'không dùng', 'không cần', 'if là đủ', 'if đơn giản', 'chưa cần', 'chưa nên', 'dạ không', 'không ạ', 'theo em là không', 'em nghĩ là không', 'if else cho gọn', 'không đáng', 'để if', 'giữ if', 'chắc không', 'không áp dụng', 'em nghĩ không', 'một câu if', 'thì if', 'if vẫn', 'dùng if cho gọn', 'viết if cho gọn'], hint: 'Pattern có giá của nó.' },
          { id: 'cost', label: 'Vì thêm class làm code phức tạp hơn mà không có lợi', w: 5, any: ['phức tạp', 'nhiều class', 'thêm class', 'nhiều lớp', 'over-engineering', 'đơn giản hơn', 'yagni', 'rườm rà', 'nhiều file', 'chẳng được lợi', 'không được lợi', 'không có lợi', 'tạo thêm', 'quá tay', 'nặng nề', 'là thừa', 'thừa thãi', 'dư thừa', 'rối hơn', 'rối rắm', 'thêm rối', 'thêm interface', 'thêm file', 'phí công', 'mất công', 'tốn công', 'cồng kềnh', 'khó đọc', 'khó hiểu', 'số lượng class', 'tăng số', 'tăng class', 'chi phí', 'không nhận lại'], hint: 'Cái giá của Strategy là gì?' } ],
          wrong: [{ any: ['em vẫn dùng', 'vẫn nên dùng', 'vẫn dùng strategy', 'có nên dùng'], fix: 'Chỉ có hai cách và gần như không đổi thì một câu `if` là đủ. Thêm class lúc này chỉ làm code rườm rà.' }],
          model: 'Không nên. Một câu if rõ ràng là đủ. Strategy làm tăng số class và mức phức tạp, chỉ đáng khi cách làm thật sự nhiều hoặc hay đổi.' },
      ] },
    { id: 'str-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Strategy cho phần chấm điểm? Nếu không dùng thì sao?',
      points: [
        { id: 'why', label: 'Mỗi trò chấm điểm một kiểu, và có thể thêm trò', w: 3, any: ['mỗi trò', 'mỗi minigame', 'từng trò', 'từng minigame', 'mỗi game', 'chấm khác nhau', 'chấm một kiểu', 'cách chấm khác', 'luật khác nhau', 'luật riêng', 'nhiều luật', 'nhiều cách chấm', 'nhiều kiểu chấm', 'công thức khác', 'thêm trò', 'thêm minigame', 'thêm game', 'trò mới', 'chấm không giống nhau', 'cách tính điểm khác', 'cách tính khác', 'tính điểm khác', 'tính điểm một kiểu', 'chấm điểm mỗi khác', 'chấm mỗi khác', 'trò nào cũng chấm khác'], hint: 'Các minigame giống hay khác nhau ở chỗ chấm điểm?' },
        { id: 'bad', label: 'Không dùng: nhiều nhánh if dồn một chỗ, sửa trò này dễ hỏng trò kia', w: 4, any: ['nhánh', 'if else', 'câu if', 'nhiều if', 'if dài', 'chuỗi if', 'match', 'switch', 'dễ hỏng', 'làm hỏng', 'dồn vào một', 'dồn hết', 'một file', 'chung một chỗ', 'ảnh hưởng trò khác', 'ảnh hưởng tới trò', 'đụng tới trò khác', 'rối', 'đống if', 'if theo', 'thêm if', 'đống điều kiện', 'nhiều điều kiện', 'code dài', 'hỏng cái kia', 'lại hư', 'bị hư', 'hư luôn', 'ảnh hưởng game khác', 'nằm chung một', 'dễ sai mấy trò'], hint: 'Thử gộp mọi luật vào một file rồi sửa luật bida.' },
        { id: 'good', label: 'Dùng rồi: thêm trò là thêm class và đăng ký, phần chung giữ nguyên', w: 3, any: ['thêm class', 'thêm một class', 'viết class mới', 'class mới', 'lớp mới', 'class riêng', 'lớp riêng', 'viết thêm class', 'đăng ký', 'giữ nguyên', 'dùng lại', 'không phải sửa', 'không cần sửa', 'kiểm tra riêng', 'test riêng', 'tạo class', 'thêm lớp', 'thêm một lớp', 'viết thêm lớp', 'riêng một lớp', 'riêng một class', 'làm thêm thẻ', 'mỗi luật một', 'khỏi sửa'], hint: 'Muốn thêm một trò mới thì làm gì?' },
      ],
      model: 'Mỗi minigame chấm điểm một kiểu: Ném bóng đếm lại từng cú ném, piano và bida có luật riêng. Nếu không dùng Strategy, một file sẽ có rất nhiều nhánh if theo tên trò, và sửa luật bida có thể làm hỏng piano. Em đặt mỗi luật vào một class riêng cùng kiểu ScoreGame. Thêm trò mới thì viết thêm một class và đăng ký nó, còn phần kiểm tra chung và lưu điểm dùng lại.',
      memo: 'Khác nhau chỗ nào thì tách chỗ đó.',
      follow: [
        { miss: 'bad', q: 'Vậy viết một chuỗi if theo tên trò thì có gì không ổn?', points: [
          { id: 'mix', label: 'Mọi luật chung một chỗ, sửa một trò dễ hỏng trò khác', w: 10, any: ['hỏng', 'ảnh hưởng', 'chung một chỗ', 'một file', 'dài', 'rối', 'khó sửa', 'khó đọc', 'khó kiểm tra', 'nhiều nhánh', 'phải sửa', 'dễ sai', 'dễ sót'], hint: 'Bạn sửa luật bida, còn piano nằm ngay bên cạnh.' } ],
          wrong: [{ any: ['không có gì không ổn', 'không sao đâu', 'dạ vẫn ổn', 'dễ sửa hơn', 'dễ thêm trò hơn'], fix: 'Chuỗi `if` càng dài càng khó sửa. Thêm một trò là phải mở lại chỗ các trò khác đang chạy tốt.' }],
          model: 'Mọi luật nằm chung một chỗ nên file rất dài. Mỗi lần thêm hay sửa một trò là phải mở đúng chỗ các trò khác đang chạy tốt, dễ làm hỏng chúng.' },
        { q: 'Dùng Strategy ở đây có điểm gì chưa trọn vẹn?', points: [
          { id: 'lim', label: 'Vẫn phải sửa chỗ đăng ký, hoặc còn vài nhánh riêng cho một trò', w: 10, any: ['đăng ký', '_init', 'danh sách', 'nhánh riêng', 'còn if', 'vẫn có if', 'vẫn còn', 'lớp học', 'piano', 'vẫn phải sửa', 'nhiều class'], hint: 'Viết class mới xong thì trò đã chạy được chưa?' } ],
          wrong: [{ any: ['không cần đăng ký', 'không phải đăng ký', 'khỏi đăng ký', 'không cần sửa gì', 'không phải sửa gì', 'trọn vẹn rồi'], fix: 'Viết class xong vẫn phải đăng ký trong `ServerScores` thì trò mới được chấm.' }],
          model: 'Thêm trò mới vẫn phải sửa một chỗ trong _init để đăng ký. Ngoài ra còn vài nhánh riêng cho Lớp học và piano.' },
      ] },
    { id: 'str-v2', level: 'co-ban', kind: 'khac', q: 'Strategy khác State ở chỗ nào? Hai pattern này nhìn rất giống nhau.',
      points: [
        { id: 'intent', label: 'Khác mục đích', w: 3, any: ['ý định', 'mục đích', 'intent', 'mục tiêu khác', 'ý đồ', 'dùng nó để làm gì', 'dùng để làm gì', 'bài toán khác', 'vấn đề khác', 'mục tiêu', 'vấn đề nó giải quyết', 'mục đích dùng', 'bài toán + khác', 'vấn đề + khác', 'nhu cầu', 'khác nhau ở chỗ dùng', 'code giống nhau nhưng', 'code thì giống nhưng', 'code giống nhưng', 'nhìn giống nhưng'], hint: 'Pattern được phân biệt bằng hình vẽ hay bằng điều gì?' },
        { id: 'st', label: 'Strategy: bên ngoài chọn cách làm, các cách không biết nhau', w: 4, any: ['nhiều cách làm', 'không dẫn sang', 'client chọn', 'bên ngoài chọn', 'người dùng chọn', 'được chọn', 'không biết nhau', 'độc lập', 'chọn thuật toán', 'chọn cách', 'client chủ động', 'client đưa', 'client truyền', 'client tự', 'client quyết định', 'client là người', 'người dùng + quyết định', 'bên ngoài quyết định', 'bên ngoài đưa', 'bên ngoài truyền', 'không cần biết đến nhau', 'không liên quan nhau', 'người gọi chọn', 'người gọi quyết định', 'mình chọn', 'ngang hàng', 'từ bên ngoài', 'truyền vào', 'tự lấy', 'mình quyết định', 'client + chọn', 'bên ngoài + chọn', 'người dùng + chọn', 'tự quyết định dùng', 'chọn một cái', 'chọn một trong', 'chọn thẻ', 'chọn kiểu', 'không liên quan với nhau', 'không dính gì nhau', 'cắm vào', 'người ngoài chọn'], hint: 'Trong quán, ai chọn thẻ để cắm vào quầy?' },
        { id: 'state', label: 'State: có luật chuyển từ trạng thái này sang trạng thái kia', w: 3, any: ['mỗi lúc phản ứng', 'chuyển trạng thái', 'tự chuyển', 'trạng thái bên trong', 'trạng thái nội bộ', 'trạng thái kế', 'trạng thái tiếp', 'tự đổi', 'tự thay đổi', 'tự nhảy', 'sang trạng thái', 'qua trạng thái', 'từ trạng thái này', 'dẫn sang', 'tự động chuyển', 'vòng đời', 'tự động đổi', 'tự nó đổi', 'chuyển sang', 'chuyển qua', 'theo sự kiện', 'đèn giao thông', 'máy giặt', 'được sang', 'luật chuyển', 'sang đang giặt', 'giặt xong', 'nhảy qua'], hint: 'Máy giặt giặt xong thì sang đâu?' },
      ],
      swap: 'Bạn đang nói ngược. Strategy là bên ngoài chọn một cách làm, các cách không biết nhau. State mới có luật chuyển từ trạng thái này sang trạng thái kia.',
      // Mỗi cụm chỉ đúng với một bên. Không dùng “đổi lúc chạy”, “giữ một object”, “có luật” vì bên nào cũng nói được.
      sides: [
        { name: ['strategy', 'stratergy', 'strategi'], says: ['không dẫn sang', 'bên ngoài chọn', 'bên ngoài tự chọn', 'bên ngoài quyết định', 'bên ngoài đưa', 'client chọn', 'client tự chọn', 'client quyết định', 'client đưa', 'người dùng chọn', 'người dùng tự chọn', 'người gọi chọn', 'mình chọn', 'mình tự chọn', 'chọn thuật toán', 'chọn cách', 'chọn một cách', 'chọn thẻ', 'cắm thẻ', 'cắm vào', 'khe cắm', 'thu ngân', 'quầy', 'kiểu giá', 'giá thành viên', 'giờ vàng', 'không biết nhau', 'không liên quan nhau', 'không liên quan với nhau', 'độc lập', 'không có luật chuyển', 'không có luật đó', 'không tự chuyển', 'không tự đổi', 'nhiều cách làm'] },
        { name: ['state'], says: ['mỗi lúc phản ứng', 'tự chuyển', 'tự động chuyển', 'tự đổi', 'tự nhảy', 'chuyển trạng thái', 'luật chuyển', 'luật từ trạng thái', 'sang trạng thái', 'trạng thái này', 'trạng thái kia', 'trạng thái kế', 'trạng thái tiếp', 'trạng thái hiện tại', 'trạng thái bên trong', 'được sang', 'đang ở', 'máy giặt', 'đang nghỉ', 'đang giặt', 'giặt xong', 'về nghỉ'] },
      ],
      wrong: [{ any: ['strategy không đổi được', 'strategy không thay đổi được lúc chạy', 'strategy cố định lúc biên dịch'], fix: 'Strategy đổi được lúc chạy. Khác biệt là **ai** quyết định đổi, không phải có đổi được hay không.' }],
      model: 'Hai pattern có code giống nhau nhưng khác mục đích. Với Strategy, bên ngoài chọn một cách làm rồi đưa vào, các cách làm không biết nhau. Với State, có luật chuyển từ trạng thái này sang trạng thái kia, ví dụ máy giặt giặt xong thì về nghỉ. Trong game, người chơi mở trò nào thì server lấy luật chấm của trò đó. Luật Ném bóng không tự đổi thành luật piano, nên đó là Strategy.',
      memo: 'Strategy được chọn, State có luật chuyển.',
      follow: [
        { q: 'Trong game, `ServerScores` tự tra luật theo mã trò. Vậy “bên ngoài chọn” ở đâu?', points: [
          { id: 'id', label: 'Mã trò do client gửi khi mở lượt quyết định luật', w: 6, any: ['mã trò', 'game id', 'client gửi', 'open_round', 'trò đang chơi', 'theo id', 'người chơi mở', 'người chơi chọn', 'người chơi bấm', 'id trò', 'tên trò', 'client chọn', 'phía client', 'mã của trò', 'chơi trò gì', 'trò nào', 'chọn trò', 'client nói', 'client + mã', 'người dùng + mã'], hint: 'Giá trị `game` đến từ đâu?' },
          { id: 'noself', label: 'Luật không tự chuyển sang luật khác', w: 4, any: ['không tự chuyển', 'không tự đổi', 'không chuyển', 'không có trạng thái', 'không có luật chuyển', 'cố định', 'độc lập', 'không biết nhau', 'không bao giờ tự', 'không tự nhảy', 'không có chuyện', 'đứng riêng', 'riêng lẻ', 'không nhảy', 'không dẫn', 'không có luật nào', 'không đổi qua', 'không + luật khác', 'không tự'], hint: 'Các luật có dẫn sang nhau không?' } ],
          wrong: [{ any: ['luật tự chuyển', 'luật tự đổi', 'luật này tự chuyển', 'luật này chuyển sang luật', 'luật này sang luật kia', 'các luật tự'], fix: 'Các luật không tự chuyển sang nhau. Mã trò do máy người chơi gửi lên quyết định luật.' }],
          model: 'Người chơi mở trò nào thì client gửi mã trò đó, và mã trò quyết định luật. Các luật độc lập, không tự chuyển sang nhau, nên không có tính chất của State.' },
      ] },
    { id: 'str-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Strategy ở đâu? Chỉ rõ Context, Strategy và các ConcreteStrategy.',
      points: [
        { id: 'feat', label: 'Tính năng: server chấm điểm minigame', w: 2, any: ['chấm điểm', 'tính điểm', 'minigame', 'luật chấm', 'kết quả lượt'], hint: 'Tính năng nào của game?' },
        { id: 'ctx', label: 'Context là ServerScores', w: 3, any: ['serverscores', 'server scores', 'server_scores'], hint: 'Class nào giữ quy trình chấm chung?' },
        { id: 'st', label: 'Strategy là ScoreGame', w: 2, any: ['scoregame', 'score game', 'score_game'], hint: 'Kiểu chung của các luật tên gì?' },
        { id: 'con', label: 'Nêu ít nhất một ConcreteStrategy', w: 3, any: ['shootoutscoregame', 'pianoscoregame', 'npcmatchscoregame', 'poolscoregame', 'badmintonscoregame', 'pingpongscoregame', 'classroomscoregame', 'shootout', 'ném bóng + piano'], hint: 'Kể tên class luật của Ném bóng hoặc piano.' },
      ],
      wrong: [{ any: ['accountstore là context', 'scoregame là context', 'context là scoregame'], fix: 'Context là `ServerScores`, nơi chấm điểm.' },
        { any: ['serverscores là strategy', 'serverscores là concretestrategy', 'serverscores là một luật', 'serverscores là kiểu chung', 'strategy là serverscores'], fix: '`ServerScores` không phải một luật chấm. Kiểu chung của các luật (Strategy) là `ScoreGame`.' }],
      model: 'Strategy nằm ở phần server chấm điểm minigame. Context là ServerScores: nơi nhận kết quả, kiểm tra, chấm rồi lưu điểm. Strategy là class cha ScoreGame, kiểu chung của mọi luật chấm. ConcreteStrategy là các luật cụ thể: ShootoutScoreGame cho Ném bóng, PianoScoreGame cho piano, PoolScoreGame cho bida. ServerScores để sẵn các luật trong bảng tra games, đưa mã trò vào là lấy ra đúng luật. Riêng trò Lớp học do server tự tính điểm nên không đi qua luồng chấm này.',
      memo: 'ServerScores hỏi, ScoreGame trả lời.',
      follow: [
        { miss: 'con', q: 'Em kể thử một luật cụ thể và cho biết nó khác luật mặc định ở điểm nào?', points: [
          { id: 'name', label: 'Tên class luật', w: 5, any: ['shootout', 'piano', 'npcmatch', 'pool', 'badminton', 'pingpong', 'classroom'], hint: 'Ném bóng dùng class nào?' },
          { id: 'diff', label: 'Điểm khác của luật đó', w: 5, any: ['phát lại', 'replay', 'đếm lại', 'recount', 'nốt', 'tỉ số', 'tỷ số', 'winner_fits', 'người thắng', 'tính lại', 'chạy lại', 'từng cú ném', 'số nốt', 'tự tính', 'tự cộng', 'không tin', 'mô phỏng', 'giả lập'], hint: 'Server kiểm tra điều gì riêng cho trò đó?' } ],
          model: 'ShootoutScoreGame ghi đè recount: server phát lại từng cú ném để tự đếm điểm, thay vì trả nguyên bản tóm tắt của client như mặc định.' },
        { q: 'Vì sao bóng rổ và bóng đá đấu với máy lại không có hai class riêng?', points: [
          { id: 'param', label: 'Luật giống nhau, chỉ khác tham số khởi tạo', w: 7, any: ['tham số', 'cùng luật', 'luật giống', 'cùng class', 'cùng một class', 'dữ liệu khác', 'khác sân', 'thời lượng', 'thông số', 'chấm y như nhau', 'chấm giống', 'cùng cách chấm', 'giống hệt nhau', 'chấm không khác', 'kích thước sân', 'khác con số', 'truyền vào constructor', 'chỉ khác số', 'luật + như nhau', 'khác cấu hình', 'chỉ khác + thời gian', 'chỉ khác + sân'], hint: 'Hai trận khác nhau ở thuật toán hay ở dữ liệu?' },
          { id: 'inst', label: 'Hai đối tượng của NpcMatchScoreGame', w: 3, any: ['npcmatchscoregame', 'npc match', 'hai đối tượng', '2 đối tượng', 'hai instance', 'basketball()', 'hai object', 'hai lần', '2 object', 'new ra hai', 'tạo hai', 'hai bản'], hint: 'Class nào được dùng chung?' } ],
          wrong: [{ any: ['có hai class riêng', 'luật khác nhau', 'mỗi trò một class riêng'], fix: 'Hai trận này dùng chung một class `NpcMatchScoreGame`, chỉ khác tham số như sân và thời lượng.' }],
          model: 'Vì luật xét tỉ số giống nhau, chỉ khác tham số như sân và thời lượng. Nên game tạo hai đối tượng của cùng class NpcMatchScoreGame.' },
      ] },
    { id: 'str-v4', level: 'ung-dung', s: 'check', q: 'Nhìn vào `_check()`: hãy giải thích luồng chạy và chỉ ra chỗ đa hình.',
      points: [
        { id: 'common', label: 'Kiểm tra chung trước: đăng nhập, lượt đang mở, thời gian', w: 4, any: ['đăng nhập', 'lượt đang mở', 'thời gian', 'too_early', 'is_logged_in', 'kiểm tra chung', 'quá sớm', 'login', 'mở lượt', 'phần chung', 'nộp điểm + nhanh', 'nhanh quá', 'xác thực', 'có lượt', 'quá nhanh', 'bước chung', 'điều kiện chung', 'cho mọi trò', 'đủ lâu', 'vào chơi chưa', 'chung cho'], hint: 'Các dòng đầu áp dụng cho mọi trò là gì?' },
        { id: 'lookup', label: 'Lấy luật từ games[game]', w: 2, any: ['games[game]', 'từ điển', 'dictionary', 'tra theo', 'theo mã trò', 'lấy luật', 'trong games', 'từ games', 'lấy ra object', 'lấy rules', 'theo tên trò', 'tra + games', 'tra bảng', 'lấy ra luật', 'lấy đúng luật', 'tìm luật', 'lấy object'], hint: 'Biến `rules` đến từ đâu?' },
        { id: 'poly', label: 'is_possible / fits_play / min_seconds chạy theo class con (đa hình)', w: 4, any: ['is_possible', 'fits_play', 'min_seconds', 'class con', 'lớp con', 'ghi đè', 'object thật', 'code của trò đó', 'override', 'tùy trò', 'tùy từng trò', 'lớp cụ thể', 'class cụ thể', 'luật con', 'đa hình + luật', 'đa hình + rules', 'polymorphism + rules', 'polymorphism + luật', 'đa hình + class con', 'đa hình + lớp con'], hint: 'Dòng nào chạy code khác nhau tùy trò?' },
      ],
      wrong: [],
      model: 'Hàm kiểm tra phần chung trước: người chơi đã đăng nhập chưa, có lượt đang mở đúng trò không. Sau đó lấy luật từ từ điển games theo mã trò. Thời gian tối thiểu cũng hỏi luật qua min_seconds. Cuối cùng gọi is_possible và fits_play. Các lời gọi trên biến rules là chỗ đa hình: cùng một dòng code nhưng Ném bóng, piano hay bida chạy phần ghi đè của lớp con tương ứng. Không có câu if nào theo tên trò.',
      memo: 'Chung kiểm trước, riêng hỏi luật.',
      follow: [
        { q: 'Nếu ai đó thêm trò mới mà quên ghi đè `is_possible()` thì sao?', points: [
          { id: 'false', label: 'Mặc định trả false nên mọi lượt bị từ chối', w: 7, any: ['false', 'từ chối', 'không hợp lệ', 'impossible', 'bị loại', 'reject', 'không lưu được điểm', 'không được nhận', 'không nhận'], hint: 'Thân mặc định của `is_possible()` trả gì?' },
          { id: 'safe', label: 'An toàn hơn nhận nhầm, nhưng không có lỗi biên dịch', w: 3, any: ['an toàn', 'không báo lỗi', 'mặc định an toàn', 'fail safe', 'không tin client', 'không có lỗi biên dịch', 'đỡ hơn', 'còn hơn', 'nhận bừa', 'chấp nhận bừa', 'không nhắc', 'không cảnh báo', 'gian lận', 'chơi thử mới biết', 'tốt hơn', 'không có cảnh báo', 'khó phát hiện', 'không ai báo', 'im lặng'], hint: 'Điều đó tốt hay xấu?' } ],
          model: 'Mặc định của ScoreGame trả false, nên mọi lượt của trò đó bị từ chối. Đó là mặc định an toàn, nhưng không có lỗi biên dịch vì phương thức đã có thân sẵn. Muốn bắt buộc như interface trong Java thì phải đánh dấu @abstract, có từ Godot 4.5.' },
      ] },
    { id: 'str-v5', level: 'tinh-huong', q: 'Nhà trường muốn thêm minigame “Đá cầu”, server phải chấm điểm. Em sẽ sửa những gì, và phần nào không phải đụng tới?',
      points: [
        { id: 'new', label: 'Viết class con mới của ScoreGame', w: 4, any: ['class con', 'lớp con', 'class mới', 'lớp mới', 'extends scoregame', 'kế thừa scoregame', 'thêm class', 'thêm một class', 'thêm lớp', 'lớp + kế thừa', 'class + kế thừa', 'class + scoregame', 'lớp + scoregame', 'file + scoregame', 'viết + scoregame'], hint: 'Luật mới đặt ở đâu?' },
        { id: 'reg', label: 'Đăng ký trong _init() của ServerScores', w: 3, any: ['_init', 'đăng ký', 'thêm vào danh sách', 'thêm vào games', 'từ điển', 'init', 'thêm một dòng', 'dòng đăng ký', 'khai báo nó', 'khai báo + serverscores', 'báo cho serverscores', 'danh sách luật', 'hàm khởi tạo', 'lúc khởi tạo', 'mảng', 'thêm nó vào', 'gắn vào', 'đưa vào danh sách', 'serverscores + biết'], hint: 'Làm sao ServerScores biết có trò mới?' },
        { id: 'keep', label: 'Không sửa phần lưu điểm, xếp hạng, kiểm tra chung', w: 3, any: ['không đụng', 'giữ nguyên', 'không đổi', 'dùng chung', 'lưu + không phải sửa', 'lưu + không cần sửa', 'lưu + không sửa', 'xếp hạng + không phải sửa', 'xếp hạng + không cần sửa', 'kiểm tra + không phải sửa', 'để nguyên', 'không động', 'khỏi sửa', 'xài lại', 'dùng lại', 'tái sử dụng', 'không ảnh hưởng', 'không bị ảnh hưởng', 'không cần động', 'không cần đụng', 'không liên quan', 'vẫn dùng', 'vẫn xài'], hint: 'Phần nào dùng lại nguyên vẹn?' },
      ],
      wrong: [{ any: ['không phải sửa file nào', 'không sửa gì cả', 'em không cần sửa gì', 'dạ không cần sửa gì', 'không cần sửa gì cả', 'không cần sửa gì hết'], fix: 'Vẫn phải sửa `_init()` để đăng ký. Nói “không sửa gì” sẽ bị bắt bẻ.' }],
      model: 'Em viết một class con mới của ScoreGame cho đá cầu, ghi đè chỗ đứng, thời gian tối thiểu, is_possible và score; nếu client gửi được từng lần chạm cầu thì ghi đè cả recount để server tự đếm. Sau đó đăng ký nó vào danh sách trong _init của ServerScores. Phần kiểm tra chung, lưu SQLite và xếp hạng không phải sửa. Em cũng nói thật: vẫn phải sửa một dòng đăng ký, nên Open/Closed chưa tuyệt đối.',
      memo: 'Một class mới, một dòng đăng ký.',
      follow: [
        { miss: 'reg', q: 'Viết xong class rồi, nhưng server báo UNKNOWN_GAME. Vì sao?', points: [
          { id: 'reg', label: 'Chưa đăng ký vào games nên tra không thấy', w: 10, any: ['đăng ký', '_init', 'games', 'từ điển', 'danh sách', 'khai báo', 'quên thêm', 'chưa thêm', 'init', 'chưa được thêm', 'không biết có class', 'chưa có trong', 'không có trong', 'không tìm thấy', 'chưa bỏ vào', 'bảng luật', 'bảng các luật', 'đặt vào', 'bổ sung', 'chưa biết trò'], hint: '`games.get(game)` trả gì?' } ],
          model: 'Vì chưa đăng ký vào từ điển games trong _init, nên games.get trả null và open_round từ chối.' },
        { q: 'Làm sao để không phải sửa cả `_init()`?', points: [
          { id: 'inj', label: 'Truyền danh sách luật từ ngoài vào hoặc tự nạp từ dữ liệu', w: 7, any: ['truyền vào', 'inject', 'tiêm', 'resource', 'quét thư mục', 'registry', 'cấu hình', 'file cấu hình', 'từ bên ngoài', 'tự động nạp', 'tự đăng ký', 'config', 'injection', 'constructor', 'quét', 'đọc từ file', 'load + script', 'nhận danh sách', 'từ ngoài vào', 'file json', 'từ ngoài', 'nạp từ', 'tự load', 'tự tìm', 'tự dò', 'plugin'], hint: 'Ai khác có thể cung cấp danh sách?' },
          { id: 'trade', label: 'Đánh đổi: phức tạp hơn, chưa chắc đáng', w: 3, any: ['phức tạp', 'đánh đổi', 'không đáng', 'chưa cần', 'khó dò', 'khó tìm', 'rườm rà', 'chưa đáng', 'khó debug', 'khó đọc', 'quá tay', 'không thấy ngay', 'lằng nhằng', 'cồng kềnh', 'không cần thiết', 'tốn công', 'phí công', 'ít trò'], hint: 'Có đáng với tám trò không?' } ],
          model: 'Có thể truyền danh sách luật từ bên ngoài vào, hoặc nạp từ một registry. Đổi lại code phức tạp và khó dò hơn; với tám trò thì một dòng đăng ký vẫn hợp lý.' },
      ] },
    { id: 'str-v6', level: 'tinh-huong', s: 'npcCheck', q: 'Bida có luật: đánh bi số 8 sai là thua ngay, dù đang dẫn điểm. Code xử lý điều này thế nào mà không làm hỏng bóng rổ?',
      points: [
        { id: 'hook', label: 'Tách bước xét người thắng thành winner_fits()', w: 4, any: ['winner_fits', 'hàm riêng', 'phương thức riêng', 'tách bước', 'hook', 'để riêng', 'hàm nhỏ', 'hàm + người thắng', 'tách + người thắng', 'bước xét', 'tách riêng', 'một hàm', 'một phương thức', 'một bước'], hint: 'Bước nào được tách thành phương thức riêng?' },
        { id: 'ov', label: 'PoolScoreGame ghi đè bước đó', w: 3, any: ['ghi đè', 'override', 'poolscoregame', 'viết lại', 'class con', 'lớp con', 'định nghĩa lại', 'bida + kế thừa', 'viết riêng'], hint: 'Class bida làm gì với phương thức đó?' },
        { id: 'keep', label: 'Phần còn lại dùng chung nên bóng rổ không đổi', w: 3, any: ['không ảnh hưởng', 'không đổi', 'giữ nguyên', 'dùng chung', 'dùng lại', 'super', 'tái sử dụng', 'bản gốc', 'bản mặc định', 'không bị gì', 'không khác gì', 'không bị ảnh hưởng', 'như cũ', 'của class cha', 'của lớp cha', 'vẫn dùng', 'vẫn chạy', 'không đụng', 'không chạm', 'vẫn như'], hint: 'Bóng rổ có chạy code mới không?' },
      ],
      wrong: [],
      model: 'Trong NpcMatchScoreGame, bước xét người thắng được tách thành phương thức riêng winner_fits. Mặc định bên nhiều điểm hơn phải thắng. PoolScoreGame kế thừa và ghi đè bước này để chấp nhận bên ít điểm vẫn thắng. Nó cũng ghi đè is_possible: gọi super để dùng lại các kiểm tra chung, rồi thêm giới hạn số bi. Bóng rổ và bóng đá vẫn chạy bản mặc định nên không ảnh hưởng. Riêng bước winner_fits giống một Template Method nhỏ nằm trong một strategy.',
      memo: 'Tách bước khác biệt, giữ phần còn lại.',
      follow: [
        { q: 'Vậy đoạn đó là Strategy hay Template Method?', points: [
          { id: 'both', label: 'Cả hai, ở hai mức khác nhau', w: 5, any: ['cả hai', 'kết hợp', 'hai mức', 'cả 2', 'phối hợp', 'cùng lúc', 'hai tầng', 'ở tầng nào', 'hai pattern', 'đi chung', 'tùy mình nhìn', 'tùy góc nhìn', 'không mâu thuẫn', 'lồng nhau', 'lồng trong', 'lồng vào', 'vừa là', 'vừa + vừa', 'đồng thời'], hint: 'Nhìn quan hệ ServerScores–ScoreGame, rồi nhìn quan hệ cha–con.' },
          { id: 'why', label: 'ServerScores với ScoreGame là Strategy; cha gọi bước lớp con ghi đè là Template Method', w: 5, any: ['kế thừa', 'class cha gọi', 'lớp cha gọi', 'composition', 'ghi đè', 'serverscores giữ', 'serverscores cầm', 'giữ một object', 'class con viết lại', 'lớp con viết lại', 'override', 'has-a', 'cha + gọi', 'cha + chừa'], hint: 'Quan hệ nào là composition, quan hệ nào là kế thừa?' } ],
          model: 'Cả hai, ở hai mức. ServerScores giữ ScoreGame qua composition là Strategy. Bên trong, class cha gọi winner_fits mà lớp con ghi đè là Template Method.' },
      ] },
    { id: 'str-v7', level: 'phan-bien', kind: 'bay', q: 'Tôi thấy `ScoreGame` là class cha chứ không phải interface, lại có thân hàm sẵn. Vậy đây là kế thừa bình thường, đâu phải Strategy?',
      points: [
        { id: 'lang', label: 'GDScript không có interface, class cha đóng vai kiểu chung', w: 3, any: ['không có interface', 'gdscript', 'không hỗ trợ interface', 'ngôn ngữ', 'lớp trừu tượng', 'class trừu tượng', 'abstract class', 'không có từ khóa', 'thay cho interface', 'thay interface', 'không có khái niệm', 'làm kiểu chung'], hint: 'GDScript có từ khóa interface không?' },
        { id: 'comp', label: 'ServerScores giữ các luật và nhờ chúng chấm (composition), không kế thừa ScoreGame', w: 5, any: ['composition', 'has-a', 'ủy quyền', 'serverscores giữ', 'giữ tham chiếu', 'giữ các', 'không kế thừa scoregame', 'delegate', 'từ điển games', 'không extends', 'giữ các object', 'chỉ giữ', 'có một dictionary', 'chuyển việc', 'ủy thác', 'không kế thừa', 'chứa các', 'chứa một', 'giao việc', 'giao cho', 'có các', 'giữ thẻ', 'nhờ thẻ', 'nhờ nó chấm', 'nhờ chúng chấm', 'gọi nó chấm', 'cầm các', 'không phải con của scoregame', 'bảng games', 'ai giữ ai'], hint: 'Quan hệ giữa ServerScores và ScoreGame là IS-A hay HAS-A?' },
        { id: 'intent', label: 'Ý định: thay luật mà không sửa nơi gọi', w: 2, any: ['ý định', 'thay thế', 'thay luật', 'không sửa', 'hoán đổi', 'mục đích', 'đổi luật', 'không cần sửa', 'không phải sửa', 'thay được', 'thêm luật', 'thay đổi luật', 'đổi được luật', 'gọi đúng luật', 'đổi thẻ'], hint: 'Pattern được nhận diện bằng ý định hay bằng từ khóa?' },
      ],
      wrong: [{ any: ['thầy nói đúng, không phải', 'không phải strategy + thầy nói đúng', 'không phải strategy + em ghi nhầm', 'dạ đúng là không phải strategy'], fix: 'Đừng nhượng bộ quá nhanh. Interface hay abstract class chỉ là cách cài; điểm quyết định là Context giữ và ủy quyền qua kiểu chung.' }],
      model: 'Thưa thầy, GDScript không có từ khóa interface nên nhóm dùng class cha làm kiểu chung; GoF cũng chấp nhận Strategy là abstract class. Điểm quyết định nằm ở quan hệ giữa ServerScores và ScoreGame: ServerScores không kế thừa ScoreGame mà giữ các luật trong bảng games rồi nhờ chúng chấm. Đó là composition và ủy quyền. Ý định cũng đúng: thay luật chấm mà không sửa nơi gọi. Kế thừa chỉ xuất hiện giữa kiểu chung và các luật cụ thể.',
      memo: 'Nhìn mũi tên từ Context, đừng nhìn từ khóa.',
      follow: [
        { miss: 'comp', q: 'Em chỉ cho tôi quan hệ HAS-A nằm ở dòng nào?', points: [
          { id: 'games', label: 'Thuộc tính games: Dictionary[String, ScoreGame]', w: 10, any: ['games', 'dictionary', 'từ điển'], hint: 'ServerScores khai báo thuộc tính nào giữ các luật?' } ],
          wrong: [{ any: ['serverscores kế thừa', 'serverscores extends', 'không có dictionary', 'không có games'], fix: '`ServerScores` không kế thừa `ScoreGame`. Nó giữ các luật trong thuộc tính `games`.' }],
          model: 'Ở thuộc tính games của ServerScores, kiểu Dictionary với giá trị là ScoreGame. Nó được nạp trong _init.' },
        { q: 'Class cha có thân mặc định thì có rủi ro gì so với interface thật?', points: [
          { id: 'silent', label: 'Quên ghi đè không bị báo lỗi, chạy theo mặc định', w: 7, any: ['quên ghi đè', 'quên override', 'không báo lỗi', 'chạy mặc định', 'âm thầm', 'không bắt buộc', 'không ai nhắc', 'không nhắc', 'lẳng lặng', 'bản của cha', 'không cảnh báo', 'quên viết lại', 'vẫn chạy bình thường', 'hàm của cha', 'không bị lỗi', 'không có lỗi', 'không ai biết', 'cứ chạy', 'vẫn chạy', 'bản có sẵn', 'quên một', 'lỡ quên', 'quên hàm', 'còn sót'], hint: 'Trình biên dịch có nhắc khi thiếu phương thức không?' },
          { id: 'mit', label: 'Giảm rủi ro bằng mặc định an toàn hoặc test', w: 3, any: ['mặc định an toàn', 'false', 'test', 'kiểm thử', 'bị từ chối', 'trả về false'], hint: 'Game giảm rủi ro thế nào?' } ],
          wrong: [{ any: ['sẽ báo lỗi ngay', 'bị báo lỗi ngay', 'sẽ báo lỗi khi biên dịch'], fix: 'Class cha đã có sẵn thân hàm nên quên ghi đè vẫn chạy, không báo lỗi. Interface thật mới báo lỗi.' }],
          model: 'Quên ghi đè thì không báo lỗi, chương trình âm thầm chạy bản mặc định. Game giảm rủi ro bằng mặc định an toàn: is_possible trả false.' },
      ] },
    { id: 'str-v8', level: 'phan-bien', s: 'rows', q: 'Em nói thiết kế tuân thủ Open/Closed. Nhưng `_rows()` vẫn có `if` cho Lớp học và thêm trò vẫn phải sửa `_init()`. Em giải thích sao?',
      points: [
        { id: 'admit', label: 'Thừa nhận chưa tuân thủ tuyệt đối', w: 4, any: ['chưa hoàn toàn', 'chưa trọn vẹn', 'chưa tuyệt đối', 'đúng là', 'thừa nhận', 'hạn chế', 'không tuyệt đối', 'chưa khép kín', 'một phần', 'chưa đóng', 'công nhận', 'chưa đạt', 'tương đối', 'chưa trọn', 'chưa hẳn', 'thầy chỉ đúng', 'đồng ý', 'chưa đúng hết', 'không hoàn toàn', 'em nhận', 'điểm yếu', 'nhược điểm', 'vi phạm', 'chỉ đạt', 'thầy đúng', 'chưa đủ', 'chưa làm tới', 'còn hở', 'vẫn hở', 'chưa kín', 'đáng lẽ', 'chưa làm được'], hint: 'Nên bắt đầu bằng cách bảo vệ hay thừa nhận?' },
        { id: 'where', label: 'Phần đóng: quy trình chấm không đổi khi thêm luật', w: 3, any: ['quy trình', '_check', 'finish_round', 'không phải sửa', 'phần chấm', 'không sửa', 'luồng', 'giữ nguyên', 'phần đóng', 'đóng được', 'không phải đụng', 'không đụng', 'phần chính', 'các bước chấm', 'thuật toán chung', 'các bước kiểm tra', 'không bị đụng', 'không bị sửa', 'không bị ảnh hưởng'], hint: 'Phần nào thật sự đóng với thay đổi?' },
        { id: 'fix', label: 'Nêu cách cải thiện: đưa nhánh vào phương thức của ScoreGame', w: 3, any: ['đưa vào scoregame', 'thêm phương thức', 'classroomscoregame', 'ghi đè', 'registry', 'chuyển vào', 'đưa nhánh', 'cải tiến', 'refactor', 'hàm trong scoregame', 'vào scoregame', 'cho scoregame', 'override', 'chuyển thành một hàm', 'chuyển thành phương thức', 'class con tự viết', 'scoregame + hàm', 'scoregame + phương thức', 'scoregame + method', 'để luật tự', 'đa hình', 'mỗi luật tự', 'luật tự', 'bản riêng', 'trong lớp cha', 'trong class cha', 'khai báo thêm', 'thêm một method', 'thêm một hàm', 'thêm một phương thức'], hint: 'Nhánh Lớp học nên chuyển đi đâu?' },
      ],
      wrong: [{ any: ['này tuân thủ hoàn toàn', 'vẫn tuân thủ hoàn toàn', 'đã tuân thủ hoàn toàn', 'em tuân thủ hoàn toàn', 'này hoàn toàn tuân thủ', 'vẫn hoàn toàn tuân thủ', 'đã hoàn toàn tuân thủ', 'này tuyệt đối tuân thủ', 'vẫn tuyệt đối tuân thủ'], fix: 'Đừng khẳng định tuyệt đối khi code cho thấy ngoại lệ. Báo cáo của nhóm cũng ghi rõ hạn chế này.' }],
      model: 'Thầy nói đúng, thiết kế chưa tuân thủ tuyệt đối và báo cáo có ghi hạn chế này. Phần đóng là quy trình chấm: _check và finish_round không phải sửa khi thêm luật. Ba chỗ còn mở là dòng đăng ký trong _init, nhánh Lớp học trong _rows, và notes_heard còn gọi thẳng PianoScoreGame. Cách cải thiện là thêm phương thức lấy bảng xếp hạng vào ScoreGame rồi để ClassroomScoreGame ghi đè; phần lọc nốt của piano cũng làm tương tự. Theo em, mỗi chỗ mới có một ngoại lệ nên chưa gấp.',
      memo: 'Thừa nhận, khoanh vùng, nêu cách sửa.',
      follow: [
        { q: 'Vậy tại sao chưa sửa luôn?', points: [
          { id: 'one', label: 'Chỉ có một ngoại lệ, tổng quát hóa sớm là thừa', w: 7, any: ['một ngoại lệ', 'chỉ một', 'chỉ có một', 'chưa cần', 'sớm', 'yagni', 'over-engineering', 'mới có một', 'mới có mỗi', 'duy nhất', 'chưa đáng', 'là thừa', 'dư thừa', 'thì dư', 'đúng một trường hợp', 'đúng một ngoại lệ', 'một trường hợp', 'mỗi lớp học', 'chỉ lớp học', 'phí công', 'mới một', 'mới biết', 'hiện chỉ', 'chỉ có lớp học'], hint: 'Có bao nhiêu trò cần cách xếp hạng riêng?' },
          { id: 'when', label: 'Sẽ sửa khi có trò thứ hai cần', w: 3, any: ['khi có thêm', 'trò thứ hai', 'khi cần', 'sau này', 'lúc đó', 'có thêm trò', 'nếu có trò', 'mai mốt', 'chừng nào', 'khi nào có', 'đợi có', 'đợi khi', 'đợi thêm', 'khi xuất hiện', 'lúc ấy', 'trò tiếp theo', 'trò khác cũng', 'thêm một trò', 'về sau', 'tới lúc', 'có thêm', 'bữa nào', 'khi có'], hint: 'Khi nào thì đáng sửa?' } ],
          model: 'Vì mới có một ngoại lệ, tổng quát hóa sớm chỉ làm kiểu chung phình ra. Khi có trò thứ hai cần xếp hạng riêng thì nên chuyển.' },
      ] },
  ],

  cheat: {
    say: 'Server chấm nhiều minigame theo cùng một quy trình nhưng khác luật. `ServerScores` giữ quy trình, mỗi luật là một class con của `ScoreGame`, tra theo mã trò.',
    keys: ['`ServerScores.games`: từ điển mã trò → luật', '`_check()` → `recount()` → `score()` → `rewards()`', 'Ném bóng: server phát lại cú ném, không tin client'],
    admit: 'Còn sửa `_init()` để đăng ký; `_rows()` có nhánh riêng cho Lớp học.',
    trap: '“`ScoreGame` là class cha, không phải interface, sao là Strategy?” → Vì `ServerScores` giữ các luật và nhờ chúng chấm, chứ không kế thừa. GDScript không có interface nên dùng class cha làm kiểu chung.',
  },
};
