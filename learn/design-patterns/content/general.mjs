// Phần dùng chung: lộ trình 6 giờ, bảng so sánh, bài nhận diện pattern, câu hỏi tổng hợp và những chỗ tài liệu mâu thuẫn nhau.
const learn = id => ({ id: 'p-' + id, kind: 'pattern', pattern: id });
const rest = (n, t) => ({ id: 'rest' + n, kind: 'rest', t: 'Nghỉ', min: 10, why: t });

export default {
  // Tên cố ý không có trong code game: ví dụ đời thường, tài liệu, hoặc thứ đã bị xóa.
  allow: ['FormController', 'VideoTool', 'convert', 'DESIGN_RATIONALE', 'power_changed', 'week_adds_up', '_cli'],

  // Tổng đúng 360 phút (bộ build kiểm tra).
  plan: [
    { id: 'base', kind: 'base', t: 'Nền tảng: sáu bài ngắn', min: 15, why: 'Class, object giữ object, kế thừa, interface, đa hình. Đã vững thì chỉ làm phần Kiểm tra nhanh rồi đi tiếp.' },
    { id: 'start', kind: 'start', t: 'Xem cách học và làm bài đoán đầu vào', min: 5, href: '#dau-vao', why: 'Đoán trước khi học giúp nhớ lâu hơn, dù đoán sai.' },
    { ...learn('strategy'), min: 23 }, { ...learn('template-method'), min: 23 }, { ...learn('state'), min: 23 },
    { id: 'mix1', kind: 'review', t: 'Ôn xen kẽ ba pattern về hành vi thay đổi', min: 10, href: '#on-tap', why: 'Ba pattern này dễ lẫn nhất, nên trộn ngay khi còn mới.' },
    rest(1, 'Rời màn hình. Tự kể lại Strategy cho chính mình khi đi lại.'),
    { ...learn('observer'), min: 25 }, { ...learn('mediator'), min: 25 }, { ...learn('facade'), min: 24 },
    { id: 'mix2', kind: 'review', t: 'Ôn các câu đến hạn', min: 5, href: '#on-tap', why: 'Câu sai hoặc chưa vững ở hai khối trước nay đã đến hạn.' },
    rest(2, 'Uống nước. Tự kể lại Mediator bằng một câu chuyện của bạn.'),
    { ...learn('command'), min: 25 }, { ...learn('memento'), min: 25 }, { ...learn('builder'), min: 24 },
    { id: 'mix3', kind: 'review', t: 'Ôn các câu đến hạn', min: 5, href: '#on-tap', why: 'Ba pattern này chưa đủ vai trò so với GoF nên hay bị phản biện nhất.' },
    rest(3, 'Nghỉ hẳn. Phần sau cần nói nhiều.'),
    { id: 'compare', kind: 'compare', t: 'Phân biệt 9 pattern và các bẫy', min: 25, href: '#so-sanh', why: 'Thầy cô rất hay hỏi “khác gì với…”. Bấm từng cặp, tự nói rồi mới đọc.' },
    { id: 'exam', kind: 'exam', t: 'Thi thử toàn bộ', min: 30, href: '#thi-thu', why: 'Nói thành tiếng, bấm giờ, không mở tài liệu.' },
    { id: 'fix', kind: 'fix', t: 'Vá lỗ hổng, đọc lại cheat sheet', min: 18, href: '#tien-do', why: 'Chỉ học lại đúng những ý còn thiếu.' },
  ],

  // Nút chọn nhanh ở trang So sánh.
  pairs: [['strategy', 'state'], ['strategy', 'template-method'], ['observer', 'mediator'], ['mediator', 'facade'], ['command', 'strategy'], ['command', 'memento'], ['builder', 'template-method']],

  matrix: [
    { id: 'strategy', sign: 'Một việc có nhiều cách làm, sau này còn thêm cách mới', move: 'Mỗi cách làm là một class. Cần cách nào thì gắn cách đó vào', rel: 'Composition', key: 'Bên ngoài chọn cách làm', game: '`ServerScores` + `ScoreGame`' },
    { id: 'template-method', sign: 'Các quy trình giống nhau, chỉ khác vài bước', move: 'Class cha giữ thứ tự, class con điền vài bước', rel: 'Kế thừa', key: 'Class cha gọi xuống class con', game: '`PoolPointer` + `PoolPowerBar`' },
    { id: 'state', sign: 'Cùng một lời gọi, mỗi lúc phản ứng một kiểu', move: 'Mỗi trạng thái là một class. Đang ở trạng thái nào thì làm theo class đó', rel: 'Composition (chuẩn), enum (game)', key: 'Có luật chuyển từ trạng thái này sang trạng thái kia', game: '`ModeController`' },
    { id: 'observer', sign: 'Một nơi thay đổi, nhiều nơi cần biết', move: 'Ai cần thì đăng ký. Có tin mới thì báo cho tất cả', rel: 'Một – nhiều', key: 'Nơi báo tin chỉ giữ danh sách, không cần biết từng bên nghe là ai', game: '`QuestTracker` và signal' },
    { id: 'mediator', sign: 'Nhiều bên phải phối hợp với nhau', move: 'Các bên báo cho người đứng giữa, người đó quyết định', rel: 'Nhiều – một – nhiều', key: 'Có một nơi biết ai làm gì tiếp theo', game: '`GameplayRoot`' },
    { id: 'facade', sign: 'Bên ngoài phải gọi quá nhiều class bên trong', move: 'Đặt một class phía trước, bên ngoài chỉ gọi class đó', rel: 'Một chiều vào trong', key: 'Các class bên trong không cần biết có class đứng trước', game: '`ServerMatchHub`' },
    { id: 'command', sign: 'Muốn cất, xếp hàng, gửi đi hoặc hoàn tác một yêu cầu', move: 'Ghi mỗi yêu cầu thành một object', rel: 'Invoker – Command – Receiver', key: 'Object nói “làm việc gì”', game: '`Intent`' },
    { id: 'memento', sign: 'Muốn quay về như lúc trước', move: 'Object tự chụp lại mình, nơi khác chỉ cất giúp', rel: 'Originator – Memento – Caretaker', key: 'Thứ được cất là một tình trạng', game: '`MatchSim.snapshot()`' },
    { id: 'builder', sign: 'Tạo một thứ có nhiều phần, phải làm nhiều bước', move: 'Giao việc lắp cho một object riêng', rel: 'Creational', key: 'Làm xong các bước thì nhận được một món hoàn chỉnh', game: '`CampusPixelBuilder`' },
  ],

  // Bài nhận diện: đọc tình huống, gọi tên pattern. Các lựa chọn là những pattern dễ lẫn với đáp án.
  drill: [
    { id: 'gen-d1', a: 'strategy', vs: ['state', 'template-method', 'command'], q: 'App giao hàng tính phí ship theo ba công thức. Khách bấm chọn “Nhanh”, “Tiết kiệm” hay “Hỏa tốc”, và công ty sắp thêm loại thứ tư.', why: 'Nhiều công thức cho một việc, khách chọn từ bên ngoài, sẽ còn thêm.' },
    { id: 'gen-d2', a: 'state', vs: ['strategy', 'observer', 'memento'], q: 'Nút giữa của tai nghe: đang nghe nhạc thì bấm là dừng, đang dừng thì bấm là phát, có cuộc gọi thì bấm là nghe máy.', why: 'Cùng một nút, phản ứng tùy tai nghe đang ở trạng thái nào. Không ai chọn hộ cách phản ứng.' },
    { id: 'gen-d3', a: 'observer', vs: ['mediator', 'command', 'facade'], q: 'Giảng viên đăng điểm. App điện thoại, email và trang cá nhân của sinh viên đều cập nhật. Trang đăng điểm không biết có những kênh nào.', why: 'Một nơi đổi, nhiều nơi được báo, nơi phát không biết người nhận.' },
    { id: 'gen-d4', a: 'template-method', vs: ['strategy', 'builder', 'facade'], q: 'Mọi báo cáo đều chạy: mở file, đọc dữ liệu, định dạng, đóng file. Báo cáo PDF và Excel chỉ khác bước định dạng, và là class con của `Report`.', why: 'Khung cố định ở class cha, class con thay một bước. Dấu hiệu là kế thừa.' },
    { id: 'gen-d5', a: 'mediator', vs: ['observer', 'facade', 'state'], q: 'Trong form đăng ký, chọn “Sinh viên” thì hiện ô MSSV, ẩn ô công ty và đổi nút gửi. Một class `FormController` quyết định tất cả, các ô không biết nhau.', why: 'Luật phối hợp giữa nhiều ô nằm ở một nơi. Observer chỉ đưa tin, không quyết định.' },
    { id: 'gen-d6', a: 'facade', vs: ['mediator', 'builder', 'command'], q: 'Thư viện video có 12 class. Nhóm bạn viết `VideoTool.convert(file)` để phần còn lại của app chỉ gọi một hàm. 12 class kia không biết `VideoTool` tồn tại.', why: 'Đơn giản hóa cách dùng từ bên ngoài, một chiều. Hệ con không biết Facade.' },
    { id: 'gen-d7', a: 'command', vs: ['memento', 'strategy', 'observer'], q: 'App nhà thông minh cho hẹn “tắt đèn lúc 23 giờ”. Yêu cầu được lưu vào danh sách, đến giờ mới chạy, và có thể xóa khỏi danh sách trước đó.', why: 'Yêu cầu trở thành đối tượng để cất và chạy sau.' },
    { id: 'gen-d8', a: 'memento', vs: ['command', 'state', 'builder'], q: 'App vẽ lưu lại toàn bộ bức tranh trước mỗi lần dùng bộ lọc. Bấm “Quay lại” là bức tranh về đúng như trước, và danh sách lưu không biết bên trong bản lưu có gì.', why: 'Cất trạng thái rồi trả về, giữ kín nội dung. Command sẽ cất thao tác và cách đảo ngược nó.' },
    { id: 'gen-d9', a: 'builder', vs: ['facade', 'template-method', 'strategy'], q: 'Tạo một CV: thêm thông tin, thêm học vấn, thêm dự án, có phần có phần không, rồi gọi `build()` để lấy file hoàn chỉnh.', why: 'Tạo một đối tượng nhiều phần qua nhiều bước rồi mới lấy ra.' },
    { id: 'gen-d10', a: 'strategy', vs: ['template-method', 'facade', 'state'], game: true, q: 'Trong game: cùng một dòng `rules.score(summary)`, nhưng Ném bóng, piano và bida tính khác nhau. `rules` được lấy từ một từ điển.', why: '`ServerScores` giữ luật qua composition và ủy quyền. Từ điển là nơi chọn.' },
    { id: 'gen-d11', a: 'template-method', vs: ['strategy', 'observer', 'command'], game: true, q: 'Trong game: `PoolPointer._let_go()` gọi `_released()`, và `PoolPowerBar` ghi đè `_released()` để đánh bi.', why: 'Class cha giữ thứ tự và gọi xuống hook của class con.' },
    { id: 'gen-d12', a: 'mediator', vs: ['observer', 'facade', 'command'], game: true, q: 'Trong game: `dialogue` báo `finished`, rồi `GameplayRoot` trả lại chế độ, mở khóa nhân vật, sau đó mới ghi nhận đã nói chuyện.', why: 'Có một nơi biết bước tiếp theo là gì. Signal chỉ là cách đưa tin tới nơi đó.' },
    { id: 'gen-d13', a: 'facade', vs: ['mediator', 'observer', 'template-method'], game: true, q: 'Trong game: `NetServer` gọi một dòng `match_hub.peer_left(peer_id, dropped)`, và bốn hệ thống trận đấu được dọn đúng cách. Xét riêng quan hệ giữa `NetServer` và `match_hub`.', why: 'Client gọi một giao diện đơn giản, phần phức tạp nằm sau nó. Class này cũng có nét Mediator giữa các môn, nên hãy nói rõ đang xét quan hệ với `NetServer`.' },
    { id: 'gen-d14', a: 'memento', vs: ['command', 'state', 'observer'], game: true, q: 'Trong game: client giữ tối đa 12 dãy byte từ server mà không đọc bên trong, rồi đưa lại cho `MatchSim.restore()`.', why: '`MatchSim` tự chụp và tự đọc, `MatchClient` chỉ giữ. Đây là biến thể.' },
    { id: 'gen-d15', a: 'command', vs: ['memento', 'strategy', 'state'], game: true, q: 'Trong game: mỗi nhịp, hướng chạy và các nút đang giữ được gói thành một đối tượng có `seq`, được xếp hàng ở server và dùng lại để dự đoán ở client.', why: 'Thao tác được biến thành đối tượng để đánh số, gửi và chạy lại. Áp dụng một phần vì không có `execute()`.' },
    { id: 'gen-d16', a: 'state', vs: ['strategy', 'mediator', 'memento'], game: true, q: 'Trong game: đang mở bản đồ thì phím di chuyển không có tác dụng, đóng lại thì có. Một đối tượng giữ đúng một chế độ tại mỗi thời điểm.', why: 'Hành vi phụ thuộc chế độ hiện tại. Đây là biến thể dùng enum.' },
    { id: 'gen-d17', a: 'observer', vs: ['mediator', 'state', 'facade'], game: true, q: 'Trong game: `QuestTracker` phát `quest_updated`; thẻ nhiệm vụ đổi chữ, mũi tên đổi hướng. Thêm tiếng động mà không sửa `QuestTracker`.', why: 'Người nghe tự đăng ký. Nơi phát không đổi khi có thêm người nghe.' },
    { id: 'gen-d18', a: 'builder', vs: ['template-method', 'facade', 'memento'], game: true, q: 'Trong game: một công cụ đọc dữ liệu bố cục rồi lần lượt vẽ nền, dựng hàng rào, đặt nhà, trồng cây để có một scene khuôn viên.', why: 'Nhiều bước để ra một sản phẩm phức tạp. Đây là biến thể vì không có Builder trừu tượng và Director riêng.' },
  ],

  viva: [
    { id: 'gen-v1', level: 'co-ban', core: true, q: 'Design pattern là gì? Vì sao không tự nghĩ ra cách giải mỗi lần gặp vấn đề?',
      points: [
        { id: 'def', label: 'Lời giải đã được đúc kết cho một vấn đề thiết kế hay gặp', w: 4, any: ['lời giải', 'giải pháp', 'cách giải quyết', 'đúc kết', 'solution', 'kinh nghiệm', 'kiểm chứng', 'tổng kết', 'người đi trước', 'hay gặp', 'thường gặp', 'lặp đi lặp lại', 'dạng bài', 'công thức chung'], hint: 'Pattern là câu trả lời cho loại câu hỏi nào?' },
        { id: 'notcode', label: 'Là khuôn mẫu để vận dụng, không phải code có sẵn', w: 3, any: ['không phải code', 'không phải thư viện', 'không phải là thư viện', 'không phải đoạn code', 'không chép', 'khung sườn', 'nguyên xi', 'tự chỉnh', 'chỉnh lại', 'chỉnh theo', 'điều chỉnh', 'khuôn mẫu', 'ý tưởng', 'bản thiết kế', 'mô tả', 'vận dụng', 'không copy', 'tùy ngữ cảnh', 'tùy bối cảnh'], hint: 'Có copy một pattern rồi dán vào dự án được không?' },
        { id: 'talk', label: 'Có ngôn ngữ chung và thiết kế dễ thay đổi hơn', w: 3, any: ['ngôn ngữ chung', 'từ vựng chung', 'tên chung', 'hiểu nhau', 'ai cũng hiểu', 'thêm tính năng', 'dễ sửa', 'giao tiếp', 'trao đổi', 'dễ bảo trì', 'dễ mở rộng', 'dễ thay đổi', 'tái sử dụng', 'linh hoạt'], hint: 'Khi cả nhóm cùng biết tên pattern thì được lợi gì?' } ],
      wrong: [{ any: ['càng nhiều pattern càng tốt', 'dùng nhiều pattern thì tốt', 'pattern là thư viện'], fix: 'Pattern có giá là thêm class và thêm gián tiếp. Chỉ dùng khi có vấn đề thật.' }],
      model: 'Design pattern là một lời giải đã được đúc kết cho một vấn đề thiết kế hay gặp, trong một ngữ cảnh nhất định. Nó không phải code có sẵn để chép mà là khuôn mẫu, em phải vận dụng cho phù hợp với ngôn ngữ và bài toán. Dùng pattern thì đỡ mò lại từ đầu, nhóm có ngôn ngữ chung để trao đổi, và thiết kế dễ mở rộng, dễ bảo trì hơn. Đổi lại code có thêm lớp trung gian, nên chỉ dùng khi thật sự có vấn đề đó.',
      memo: 'Vấn đề, ngữ cảnh, lời giải, cái giá.',
      follow: [{ q: 'Khi nào thì không nên dùng pattern?', points: [
        { id: 'simple', label: 'Khi bài toán đơn giản hoặc chưa có nhu cầu thay đổi', w: 6, any: ['đơn giản', 'bài toán dễ', 'một câu if', 'chưa cần', 'không thay đổi', 'ít thay đổi', 'không đổi', 'ít đổi', 'chưa thấy + đổi', 'nhỏ', 'yagni'], hint: 'Pattern giải quyết sự thay đổi. Nếu không có thay đổi thì sao?' },
        { id: 'cost', label: 'Vì tăng độ phức tạp', w: 4, any: ['phức tạp', 'nhiều class', 'thêm class', 'nhiều lớp', 'khó đọc', 'over engineering', 'gián tiếp', 'làm rối', 'rối hơn', 'tốn công'], hint: 'Cái giá là gì?' } ],
        model: 'Khi bài toán đơn giản và chưa có nhu cầu thay đổi. Lúc đó pattern chỉ làm code phức tạp hơn vì thêm nhiều class.' }] },
    { id: 'gen-v2', level: 'co-ban', q: 'Chín pattern của em thuộc những nhóm nào của GoF? Ba nhóm đó khác nhau ở điểm gì?',
      points: [
        { id: 'groups', label: 'Ba nhóm: Creational, Structural, Behavioral', w: 4, any: ['creational + structural + behavioral', 'khởi tạo + cấu trúc + hành vi', 'tạo đối tượng + cấu trúc + hành vi', 'creational + structural', 'khởi tạo + cấu trúc', 'tạo dựng + cấu trúc', 'nhóm tạo + cấu trúc'], hint: 'GoF chia pattern theo mục đích thành mấy nhóm?' },
        { id: 'one', label: 'Builder thuộc Creational, Facade thuộc Structural', w: 3, any: ['builder + creational', 'builder + khởi tạo', 'builder + tạo đối tượng', 'facade + structural', 'facade + cấu trúc'], hint: 'Chỉ có hai pattern không thuộc nhóm hành vi.' },
        { id: 'rest', label: 'Bảy pattern còn lại thuộc Behavioral', w: 3, any: ['bảy + behavioral', '7 + behavioral', 'còn lại + behavioral', 'còn lại + hành vi', 'bảy + hành vi', '7 + hành vi', 'pattern khác + behavioral', 'pattern khác + hành vi', 'strategy + observer + command + behavioral', 'strategy + observer + command + hành vi'], hint: 'Strategy, Observer, Command… nói về điều gì?' } ],
      wrong: [{ any: ['builder thuộc structural', 'facade thuộc behavioral', 'facade thuộc hành vi', 'mediator thuộc structural', 'mediator thuộc nhóm structural', 'mediator là structural', 'mediator thuộc nhóm cấu trúc', 'mediator thuộc cấu trúc'], fix: 'Builder là Creational, Facade là Structural, Mediator là Behavioral.' }],
      model: 'GoF chia thành ba nhóm theo mục đích. Creational lo việc tạo đối tượng, trong chín pattern của em có Builder thuộc nhóm này. Structural lo cách ghép các class thành cấu trúc lớn hơn, có Facade. Behavioral lo cách các đối tượng phân chia trách nhiệm và liên lạc với nhau, gồm bảy pattern còn lại: Strategy, Observer, Template Method, Mediator, Memento, State và Command.',
      memo: 'Tạo: Builder. Ghép: Facade. Còn lại là hành vi.',
      follow: [{ q: 'Facade và Mediator nhìn giống nhau, sao lại khác nhóm?', points: [
        { id: 'f', label: 'Facade nói về cấu trúc: giao diện đơn giản, một chiều', w: 5, any: ['đơn giản', 'một chiều', 'giao diện', 'che', 'cấu trúc', 'structural', 'cửa vào', 'dễ dùng', 'gọn'], hint: 'Facade giúp ai?' },
        { id: 'm', label: 'Mediator nói về hành vi: phối hợp nhiều đối tượng qua lại', w: 5, any: ['phối hợp', 'qua lại', 'hai chiều', 'điều phối', 'giao tiếp', 'liên lạc', 'trao đổi', 'ai làm gì', 'behavioral', 'hành vi'], hint: 'Mediator quyết định điều gì?' } ],
        model: 'Facade là chuyện cấu trúc: đặt một giao diện đơn giản phía trước, gọi một chiều vào trong. Mediator là chuyện hành vi: điều phối việc liên lạc qua lại giữa các đối tượng.' }] },
    { id: 'gen-v3', level: 'ung-dung', core: true, q: 'Trong đồ án, pattern nào áp dụng đầy đủ, pattern nào chỉ là biến thể hay một phần? Em dựa vào đâu để phân loại?',
      points: [
        { id: 'full', label: 'Đầy đủ: Strategy, Observer, Template Method, Mediator, Facade', w: 4, any: ['strategy + observer + facade', 'strategy + observer + mediator', 'strategy + template + observer', 'năm pattern + đầy đủ', '5 pattern + đầy đủ', 'năm cái + đủ', '5 cái + đủ', 'năm cái + trọn vẹn', '5 cái + trọn vẹn'], hint: 'Năm pattern đầu của báo cáo là gì?' },
        { id: 'var', label: 'Biến thể: Memento, Builder, State; một phần: Command', w: 3, any: ['memento + builder + state', 'memento + builder + biến thể', 'state + biến thể', 'command + một phần', 'bốn + biến thể', '4 + biến thể'], hint: 'Bốn pattern nào thiếu vai trò so với GoF?' },
        { id: 'how', label: 'Dựa vào ý định và các vai trò còn thiếu so với GoF', w: 3, any: ['vai trò', 'ý định', 'mục đích', 'thiếu', 'so với gof', 'cấu trúc chuẩn', 'đối chiếu', 'sơ đồ gốc', 'sơ đồ chuẩn', 'so code', 'đủ các thành phần'], hint: 'So sánh code với cái gì để biết đủ hay thiếu?' } ],
      wrong: [{ any: ['cả chín pattern đều', 'cả 9 pattern đều', 'cả chín đều đầy đủ', 'cả 9 đều đầy đủ', 'tất cả đều đầy đủ', 'áp dụng đầy đủ cả chín'], fix: 'Báo cáo tự ghi bốn pattern là biến thể hoặc một phần. Nói “đầy đủ hết” là tự làm khó mình.' }],
      model: 'Nhóm đối chiếu ý định và từng vai trò của GoF với code. Năm pattern đủ các vai trò chính là Strategy, Template Method, Observer, Mediator và Facade; khác biệt còn lại chỉ ở cách cài, ví dụ Mediator không có interface trừu tượng. Ba pattern là biến thể: State chỉ dùng enum, Memento không có class riêng cho bản lưu, Builder không có interface trừu tượng và Director độc lập. Command mới áp dụng một phần vì Intent không có execute. Chỗ nào thiếu vai trò, báo cáo ghi rõ thiếu gì.',
      memo: '5 đủ, 3 biến thể, 1 một phần.',
      follow: [{ q: 'Vậy tính cả bốn pattern đó vào báo cáo có gượng không?', points: [
        { id: 'intent', label: 'Vẫn giữ được ý định cốt lõi của pattern', w: 6, any: ['ý định', 'mục đích', 'cốt lõi', 'vấn đề', 'bản chất', 'cùng bài toán', 'tinh thần'], hint: 'Điều gì còn giống GoF?' },
        { id: 'honest', label: 'Đã ghi rõ mức độ và phần thiếu', w: 4, any: ['ghi rõ', 'nói rõ', 'thừa nhận', 'biến thể', 'một phần', 'trung thực', 'không nhận', 'mức độ', 'không nói là chuẩn', 'không hề nói là chuẩn'], hint: 'Báo cáo gọi chúng là gì?' } ],
        model: 'Không gượng nếu nói đúng mức. Chúng vẫn giải đúng vấn đề và giữ ý định cốt lõi của pattern, còn báo cáo ghi rõ là biến thể hoặc một phần và nêu phần thiếu.' }] },
    { id: 'gen-v4', level: 'ung-dung', q: 'Kể một tình huống trong game mà nhiều pattern phối hợp với nhau. Mỗi pattern lo việc gì?',
      points: [
        { id: 'scene', label: 'Nêu một luồng cụ thể (nói chuyện, nhiệm vụ, trận bóng, chấm điểm)', w: 3, any: ['nói chuyện', 'trò chuyện', 'bảo vệ', 'hội thoại', 'nhiệm vụ', 'trận bóng', 'trận đấu', 'bóng rổ', 'bida', 'chấm điểm', 'bấm e', 'nhấn e'], hint: 'Chọn một việc người chơi làm, ví dụ nói chuyện với bảo vệ.' },
        { id: 'two', label: 'Gọi tên ít nhất hai pattern trong luồng đó', w: 4, any: ['observer + mediator', 'mediator + state', 'command + memento', 'strategy + template', 'observer + state', 'facade + command', 'observer + strategy', 'observer + template', 'observer + command', 'observer + memento', 'mediator + facade'], hint: 'Signal là pattern gì? Nơi quyết định bước tiếp theo là pattern gì?' },
        { id: 'split', label: 'Nói rõ phần việc của từng pattern', w: 3, any: ['đưa tin', 'báo', 'điều phối', 'phối hợp', 'khóa', 'giữ trạng thái', 'chế độ', 'xếp hàng', 'khôi phục', 'luật', 'phát tin', 'phát signal', 'chỉ đạo', 'quyết định', 'chụp', 'gói thành'], hint: 'Mỗi pattern trong luồng đó lo phần nào?' } ],
      wrong: [],
      model: 'Khi người chơi nói chuyện với bảo vệ có ba pattern cùng làm việc. Các hệ thống phát signal để báo việc đã xảy ra, đó là Observer. GameplayRoot nghe rồi điều phối bước tiếp theo, đó là Mediator. ModeController chuyển sang chế độ DIALOGUE và báo mode_changed, nhờ đó GameplayRoot khóa di chuyển; phần giữ chế độ là State dạng biến thể. Trong trận bóng rổ trực tuyến thì Command và Memento đi cặp: Intent được xếp hàng gửi lên, còn bản chụp trạng thái được khôi phục ở client rồi chạy lại các Intent chưa được trả lời.',
      memo: 'Observer đưa tin, Mediator quyết định, State giữ chế độ.',
      follow: [{ q: 'Trong trận bóng rổ trực tuyến, nếu bỏ Memento mà giữ Command thì sao?', points: [
        { id: 'drift', label: 'Client tự đoán sẽ lệch dần với server', w: 6, any: ['lệch', 'sai khác', 'sai dần', 'khác nhau', 'không khớp', 'khác server', 'mất đồng bộ', 'trôi'], hint: 'Client dựa vào đâu để sửa sai?' },
        { id: 'base', label: 'Vì không có trạng thái gốc để lùi về', w: 4, any: ['trạng thái gốc', 'lùi về', 'khôi phục', 'restore', 'bản chụp', 'snapshot', 'mốc', 'sửa lại theo server'], hint: 'Trước khi chạy lại Intent, client cần có gì?' } ],
        model: 'Client chỉ còn tự đoán nên sẽ lệch dần với server, vì không có bản chụp nào để khôi phục về rồi mới chạy lại các Intent.' }] },
    { id: 'gen-v5', level: 'tinh-huong', core: true, q: 'Vì sao em không liệt kê Singleton, dù game nào cũng có những đối tượng dùng chung?',
      points: [
        { id: 'no', label: 'Dự án không khai báo autoload nào', w: 4, any: ['không có autoload', 'không khai báo autoload', 'không dùng autoload', 'không + autoload', 'chẳng + autoload', 'chưa + autoload', 'không có class nào tự', 'không có singleton'], hint: 'Trong Godot, Singleton thường xuất hiện dưới dạng gì?' },
        { id: 'inject', label: 'Đối tượng dùng chung được tạo ở lớp khung rồi truyền vào', w: 4, any: ['truyền vào', 'inject', 'tiêm', 'configure', 'bind', 'tạo ở', 'lớp khung', 'truyền đi', 'đưa cho', 'đưa vào', 'gắn vào', 'tham số', 'gameplayroot tạo', 'dependency injection'], hint: 'Vậy các hệ thống lấy đối tượng chung từ đâu?' },
        { id: 'why', label: 'Tránh phụ thuộc ẩn, dễ kiểm thử', w: 2, any: ['phụ thuộc ẩn', 'dễ kiểm thử', 'dễ test', 'toàn cục', 'global', 'rõ phụ thuộc', 'phụ thuộc rõ', 'biết class phụ thuộc', 'viết test', 'test tự', 'test riêng'], hint: 'Singleton có nhược điểm gì?' } ],
      wrong: [{ any: ['gameplayroot là singleton', 'gameplayroot chính là singleton', 'gameshell là singleton', 'gameshell chính là singleton', 'questtracker là singleton', 'questtracker chính là singleton', 'dùng autoload cho'], fix: 'Chỉ có một đối tượng lúc chạy không làm nó thành Singleton. Singleton là class tự bảo đảm chỉ có một và cho truy cập toàn cục.' }],
      model: 'Vì trong code không có. Dự án không khai báo autoload nào, mà autoload là cách Godot hay làm Singleton. Những đối tượng dùng chung như QuestTracker được tạo ở lớp khung GameplayRoot rồi truyền vào nơi cần qua configure hoặc bind. Cách này làm phụ thuộc hiện rõ và dễ kiểm thử, vì test tự tạo đối tượng riêng. Chỉ có một đối tượng lúc chạy chưa phải là Singleton.',
      memo: 'Một đối tượng không có nghĩa là Singleton.',
      follow: [{ q: 'Game có class tên `PlayerProxy`. Vậy có phải Proxy pattern không?', points: [
        { id: 'no', label: 'Không, tên giống nhưng không kiểm soát truy cập', w: 6, any: ['không phải', 'không kiểm soát', 'không cùng giao diện', 'chỉ hiển thị', 'chỉ là tên', 'trùng tên', 'giống tên', 'không đứng ra'], hint: 'Proxy pattern đứng thay ai, để làm gì?' },
        { id: 'what', label: 'Nó hiển thị người chơi khác trên máy mình', w: 4, any: ['hiển thị', 'người chơi khác', 'bạn chơi khác', 'vẽ', 'nhân vật khác', 'nhân vật của người khác'], hint: 'Class này thực ra làm gì?' } ],
        model: 'Không phải. Class này chỉ hiển thị người chơi khác trên máy mình. Nó không có cùng giao diện với một đối tượng thật và không kiểm soát truy cập, nên chỉ giống tên.' }] },
    { id: 'gen-v6', level: 'tinh-huong', q: 'Đưa cho em một đoạn code lạ, em làm thế nào để biết nó dùng pattern gì?',
      points: [
        { id: 'prob', label: 'Hỏi vấn đề và ý định trước', w: 4, any: ['ý định', 'vấn đề', 'mục đích', 'giải quyết gì', 'giải bài toán', 'bài toán gì', 'muốn đạt', 'muốn làm gì', 'intent', 'để làm gì'], hint: 'Hai pattern cùng sơ đồ thì phân biệt bằng gì?' },
        { id: 'rel', label: 'Xem quan hệ: ai giữ ai, ai kế thừa ai, ai gọi ai', w: 3, any: ['ai giữ', 'ai gọi', 'giữ class nào', 'bên nào gọi', 'class nào gọi', 'extends', 'giữ một biến', 'kế thừa', 'composition', 'quan hệ', 'tham chiếu', 'chiều gọi'], hint: 'Trong sơ đồ lớp, nhìn vào đâu?' },
        { id: 'role', label: 'Đối chiếu vai trò, tên class chỉ là gợi ý', w: 3, any: ['vai trò', 'không dựa vào tên', 'tên chỉ là', 'đối chiếu', 'không tin vào tên', 'thành phần trong sách', 'không nhìn tên', 'tên class chỉ là'], hint: '`PlayerProxy` dạy em điều gì về tên class?' } ],
      wrong: [{ any: ['nhìn tên class là biết', 'nhìn tên là biết', 'dựa vào tên class là đủ'], fix: 'Tên dễ đánh lừa: `PlayerProxy` trong game không phải Proxy pattern.' }],
      model: 'Em hỏi ý định trước: đoạn code này giải quyết vấn đề gì, và cái gì trong đó hay thay đổi. Sau đó em xem quan hệ: ai giữ tham chiếu tới ai, ai kế thừa ai, ai gọi ai trước. Cuối cùng em đối chiếu với các vai trò của pattern nghi ngờ, thiếu vai trò nào thì gọi là biến thể. Tên class chỉ là gợi ý, ví dụ PlayerProxy trong game không phải Proxy pattern.',
      memo: 'Ý định, quan hệ, vai trò, rồi mới tới tên.',
      follow: [{ q: 'Một Context giữ một interface và ủy quyền. Đó là Strategy hay State?', points: [
        { id: 'not', label: 'Chưa kết luận được chỉ từ sơ đồ', w: 5, any: ['chưa', 'không kết luận', 'không phân biệt được', 'cái nào cũng được', 'cả hai', 'giống nhau', 'không đủ'], hint: 'Hai pattern này có sơ đồ thế nào?' },
        { id: 'ask', label: 'Phải xem ai quyết định đổi', w: 5, any: ['ai đổi', 'ai quyết định', 'bên ngoài', 'tự chuyển', 'tự đổi', 'ai chọn', 'client', 'nơi gọi chọn', 'luật chuyển', 'trạng thái kế tiếp'], hint: 'Câu hỏi phân biệt là gì?' } ],
        model: 'Chưa kết luận được vì sơ đồ giống nhau. Phải xem ai quyết định đổi và có luật chuyển hay không: bên ngoài chọn một cách làm thì là Strategy; có luật chuyển từ trạng thái này sang trạng thái kia, do Context hay chính trạng thái giữ, thì là State.' }] },
    { id: 'gen-v7', level: 'phan-bien', core: true, q: 'Tài liệu thiết kế trong repo ghi Memento “Not used”, Command “Deferred”, còn hub trận đấu là Mediator. Báo cáo của em lại nói khác. Tôi nên tin bên nào?',
      points: [
        { id: 'admit', label: 'Thừa nhận hai tài liệu dùng cách gọi khác nhau', w: 3, any: ['đúng là', 'thừa nhận', 'khác nhau', 'mâu thuẫn', 'không thống nhất', 'chưa thống nhất'], hint: 'Có nên chối là không có mâu thuẫn?' },
        { id: 'scope', label: 'Chúng nói về phạm vi khác: lưu game cục bộ, lệnh trong hội thoại', w: 4, any: ['phạm vi', 'lưu game', 'save game', 'file save', 'save cục bộ', 'hai chuyện khác', 'hai tính năng', 'lưu cục bộ', 'hội thoại', 'local save', 'chỗ khác', 'phần khác', 'việc khác', 'dialogue'], hint: 'Dòng “Not used” trong repo nói về tính năng nào?' },
        { id: 'code', label: 'Lấy code làm chuẩn, và báo cáo ghi rõ là biến thể hoặc một phần', w: 3, any: ['code', 'mã nguồn', 'biến thể', 'một phần', 'chỉ ra'], hint: 'Khi hai tài liệu khác nhau thì kiểm chứng bằng gì?' } ],
      wrong: [{ any: ['tài liệu trong repo sai', 'repo ghi sai', 'tài liệu cũ nên sai', 'tài liệu cũ viết sai', 'tài liệu viết sai', 'tài liệu ghi sai'], fix: 'Đừng đổ cho tài liệu. Dòng đó đúng trong phạm vi của nó: game không có lưu cục bộ, và hội thoại không dùng lệnh.' }],
      model: 'Đúng là hai tài liệu gọi khác nhau, vì nói về phạm vi khác nhau. Trong repo, dòng Memento Not used nói về lưu game cục bộ, còn Command Deferred nói về hiệu ứng trong hội thoại và nhiệm vụ. Báo cáo thì xét trận bóng rổ trực tuyến: MatchSim có snapshot và restore, Intent được xếp hàng và chạy lại. Còn ServerMatchHub có cả hai nét: với NetServer nó là Facade, giữa các môn nó có phần điều phối. Em lấy code làm chuẩn, và báo cáo ghi rõ là biến thể hoặc một phần.',
      memo: 'Khác phạm vi, lấy code làm chuẩn.',
      follow: [{ q: 'Vậy lúc viết trận đấu, nhóm có chủ ý dùng Memento không?', points: [
        { id: 'late', label: 'Thành thật: tên pattern được nhận diện khi viết báo cáo', w: 6, any: ['nhận diện sau', 'về sau', 'sau này', 'khi viết báo cáo', 'không chủ ý', 'nhìn lại', 'sau khi'], hint: 'Quyết định gốc trong repo gọi phần này là gì?' },
        { id: 'fit', label: 'Nhưng vấn đề và cấu trúc khớp với pattern', w: 4, any: ['khớp', 'đúng vấn đề', 'cùng ý định', 'cấu trúc', 'vai trò', 'giống'], hint: 'Vì sao vẫn gọi được là Memento?' } ],
        model: 'Tên pattern được nhận diện sau, khi viết báo cáo. Lúc làm nhóm chỉ giải bài toán đồng bộ. Nhưng vấn đề và các vai trò khớp với Memento nên gọi như vậy là hợp lý, ở mức biến thể.' }] },
    { id: 'gen-v8', level: 'phan-bien', q: 'Em có đang nhồi pattern vào cho đủ chín cái không? Có chỗ nào em thấy không nên dùng thêm pattern?',
      points: [
        { id: 'real', label: 'Mỗi pattern gắn với một vấn đề có thật trong game', w: 4, any: ['vấn đề thật', 'vấn đề có thật', 'vấn đề cụ thể', 'vấn đề riêng', 'khó khăn thật', 'khó khăn cụ thể', 'sinh ra vì', 'xuất phát từ', 'tính năng', 'nhu cầu', 'bài toán cụ thể', 'bài toán thật'], hint: 'Bảo vệ bằng định nghĩa hay bằng tính năng?' },
        { id: 'reject', label: 'Đã loại những trường hợp chỉ giống hình thức', w: 3, any: ['singleton', 'factory', 'adapter', 'proxy', 'playerproxy', 'chỉ giống', 'không tính', 'đã loại', 'không nhận'], hint: 'Báo cáo có một bảng các pattern không được tính.' },
        { id: 'limit', label: 'Có chỗ giữ đơn giản, ví dụ ModeController dùng enum', w: 3, any: ['enum', 'đơn giản', 'modecontroller', 'không cần class', 'chưa cần', 'giữ if'], hint: 'Chỗ nào GoF chuẩn sẽ là thừa?' } ],
      wrong: [{ any: ['thêm cho đủ chín', 'thêm cho đủ 9', 'vì đề yêu cầu'], fix: 'Đừng nhận là nhồi cho đủ. Mỗi pattern phải gắn với một vấn đề thật; chỗ nào chỉ giống hình thức thì báo cáo đã loại (Bảng 7.12).' }],
      model: 'Không ạ. Mỗi pattern gắn với một vấn đề cụ thể: nhiều luật chấm điểm nên có Strategy, nhiều nơi cần biết tiến độ nên có Observer. Nhóm cũng loại những chỗ chỉ giống hình thức, như Singleton, Factory Method, Adapter và PlayerProxy. Và có chỗ nhóm cố ý giữ đơn giản: ModeController dùng enum, vì sáu class trạng thái gần như rỗng thì chỉ thêm rối.',
      memo: 'Có vấn đề mới có pattern.',
      follow: [{ q: 'Nếu được làm thêm một tháng, em sẽ thêm pattern ở đâu trước?', points: [
        { id: 'where', label: 'Chỗ nhiều nhánh match theo mã trò hoặc nguồn điều khiển chưa có kiểu chung', w: 6, any: ['match', 'mã trò', 'nguồn điều khiển', 'localinput', 'aiinput', 'registry', 'kiểu chung', 'class cha', 'lớp cha', 'nguồn input', 'đăng nhập', 'adapter'], hint: 'Báo cáo mục 7.3.3 đề xuất những gì?' },
        { id: 'gain', label: 'Lợi ích: thêm trò ở ít nơi hơn, lỗi kiểu lộ sớm hơn', w: 4, any: ['ít nơi', 'ít chỗ', 'dễ thêm', 'phát hiện sớm', 'dễ mở rộng', 'sửa ít', 'sửa một nơi', 'sửa một chỗ', 'báo ngay', 'lộ sớm'], hint: 'Đổi lại được gì?' } ],
        model: 'Em ưu tiên chỗ còn nhiều nhánh match theo mã trò: gom vào một registry để thêm trò mới ở ít nơi hơn. Sau đó là lớp cha chung cho LocalInput, AIInput và TutorBot để lỗi kiểu được phát hiện sớm.' }] },
  ],

  // Những chỗ báo cáo, tài liệu repo và code hiện tại không khớp nhau. Người học nên tự nêu trước khi bị hỏi.
  traps: [
    { t: 'Memento: repo ghi “Not used”', p: 'memento', d: '`docs/DESIGN_RATIONALE.md` nói về lưu game cục bộ. Báo cáo nói về trận bóng rổ trực tuyến. Hai phạm vi khác nhau.' },
    { t: 'Command: repo ghi “Deferred”', p: 'command', d: 'PD-007 nói về hiệu ứng hội thoại và nhiệm vụ. Nguồn điều khiển thì PD-045 gọi là Strategy. Báo cáo nói về chính đối tượng `Intent`, và chỉ nhận là một phần.' },
    { t: '`ServerMatchHub`: repo gọi là Mediator, báo cáo gọi là Facade', p: 'facade', d: 'Nói rõ đang xét quan hệ nào. Với `NetServer` là Facade; giữa các môn thì có nét điều phối.' },
    { t: 'State: chỉ có enum', p: 'state', d: 'Nhận ngay là biến thể, đừng cố chứng minh là State đầy đủ.' },
    { t: 'Hình 7.30: tòa nhà không phải do Builder tạo', p: 'builder', d: 'Chú thích ghi `CampusPixelArt.tscn` nhưng ảnh chụp `main.tscn`. Các tòa nhà hoàn chỉnh được làm tay, bản do builder tạo đang bị ẩn; nền của builder này cũng bị `CampusGroundV02` che.' },
    { t: 'Builder: repo gọi các file CLI là “directors”', p: 'builder', d: '`docs/DESIGN_RATIONALE.md` ghi “campus builders + `*_cli.gd` directors”. Báo cáo nói không có Director độc lập, vì CLI chỉ gọi `build()` một lần; thứ tự các bước nằm trong chính builder.' },
    { t: '`GameplayRoot` vượt mức 150 dòng của chính nhóm', p: 'mediator', d: 'Nay 348 dòng. Thừa nhận đây là rủi ro của Mediator, rồi chỉ ra phần đã tách sang `GuidanceWiring`, `LevelLinks`.' },
    { t: '`power_changed` không còn trong code', p: 'template-method', d: 'Báo cáo còn nhắc tới. Nay `PoolPowerBar` chỉ phát `shot_asked`.' },
    { t: '`week_adds_up()` không còn trong `ScoreGame`', p: 'strategy', d: 'Đã bị xóa sau commit của báo cáo. Đừng nhắc tên phương thức này.' },
  ],
};
