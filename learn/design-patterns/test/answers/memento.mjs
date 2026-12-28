// Câu trả lời kiểu sinh viên cho năm câu cốt lõi của Memento. Viết trước khi chỉnh từ khóa.
export default {
  'mem-v1': {
    good: [
      'Dạ em hiểu là trước khi sửa cái gì đó thì object tự chụp lại mình, để lỡ hỏng thì quay về như cũ ạ. Bản chụp đó đưa cho một thằng khác giữ, gọi là Caretaker, nó chỉ giữ thôi không được mở ra xem. Dữ liệu bên trong vẫn giấu kín.',
      'Ừm, giống như em nhờ bạn Nam giữ hộ cái hộp dán kín. Tấm ảnh tự chép mình vào hộp, Nam cầm hộp mà không biết trong đó có gì, lúc cần thì em xin lại rồi làm ảnh như trước. Nhờ vậy mấy thuộc tính vẫn private.',
      'Nó giải quyết chuyện undo ạ. Có ba vai: Originator là thằng tự lưu trạng thái của nó, Memento là cái bản lưu, còn Caretaker là chỗ cất. Caretaker không đọc được bên trong nên không bị phá đóng gói.',
      'Da memento la luu lai tinh trang cua object de sau nay quay lai duoc. Originator tu chup va tu doc lai, caretaker chi giu ho chu khong mo ra, nen ben trong van giau kin a.',
      'Dạ là kiểu save game đó thầy. Đối tượng tự tạo một bản sao tình trạng lúc đó, gửi cho người giữ. Lát nữa muốn trở lại thì đưa bản sao cho nó tự đọc. Người giữ không biết bên trong là gì, class khác không đụng vào được.',
    ],
    bad: [
      'Dạ Memento là biến mỗi yêu cầu thành một object, có execute với undo, rồi một thằng Invoker giữ chồng lệnh lại để lát nữa làm ngược lại.',
      'Dạ là khi object đổi trạng thái thì nó cư xử khác đi, mỗi trạng thái là một class riêng, trạng thái này tự chuyển sang trạng thái kia.',
      'Memento là tạo ra một bản sao mới của object để xài luôn, khỏi phải new lại từ đầu, giống nhân bản vậy ạ.',
      'Memento là để quay về như cũ. Caretaker sẽ tự chụp object rồi tự đọc lại, còn Originator chỉ giữ giùm thôi, không mở ra xem.',
    ],
  },
  'mem-v9': {
    good: [
      'Dạ tại vì trận thật chạy trên server, máy người chơi phải dựng lại cả trận để vẽ. Nếu gửi từng cái một như tỉ số, đồng hồ, vị trí bóng thì dễ quên, quên một cái là hai máy lệch nhau. Nên em để trận đấu tự chụp mình rồi gửi nguyên bản đó.',
      'Vì hai bạn ngồi hai máy mà phải thấy cùng một trận ạ. Không có Memento thì chỗ gửi phải kể ra hết mấy chục giá trị, thiếu cái nào là sai mà game không báo. Có rồi thì trận tự gói lại, chỗ gửi khỏi cần biết bên trong có gì.',
      'Em dùng để đồng bộ trận đấu. Trận có nhiều thứ lắm, lỡ sót một thứ là bên này một kiểu bên kia một kiểu. Với lại sau này thêm thông số mới thì phần gửi không phải sửa, chỉ sửa trong trận thôi.',
      'Da vi may nguoi choi can du thong tin cua ca tran de ve lai. Neu khong dung thi phai tu gui tung gia tri, de bi sot roi hai may lech nhau. Dung memento thi tran tu chup, ben giu chi viec cat.',
      'Thì server nó giữ trận chính, còn máy mình chỉ vẽ lại thôi. Em cho trận tự ghi hết tình trạng vô một cái hộp rồi gửi qua, bên nhận cất hộp không cần mở. Chứ gửi lẻ tẻ từng số thì mệt, quên là lệch liền.',
    ],
    bad: [
      'Dạ dùng để người chơi hoàn tác cú ném nếu bóng không vào rổ, ném lại cho tới khi vào thì thôi ạ.',
      'Dạ vì Memento là pattern hay, giúp code sạch hơn, dễ bảo trì, dễ mở rộng, không dùng thì code rất rối.',
      'Dạ em dùng để cất tiến trình của người chơi xuống máy, lần sau mở game lên thì chơi tiếp, không dùng thì mất hết điểm.',
    ],
  },
  'mem-v3': {
    good: [
      'Dạ ở trận bóng rổ online ạ. MatchSim là Originator, nó tự chụp cả trận thành dãy byte. MatchClient ở máy người chơi là Caretaker, giữ mấy bản đó. Nói là biến thể vì mình dùng để đồng bộ chứ không phải hoàn tác.',
      'Nằm ở phần đấu bóng rổ qua mạng. Thằng trận đấu tên là match sim tự ghi mình ra một đống byte, server gửi qua, rồi match client giữ 12 bản. Khác chuẩn là không có class riêng cho bản chụp.',
      'Originator là MatchSim, Caretaker là MatchClient, còn Memento là chuỗi byte gửi từ server. Biến thể tại chụp ở server mà dựng lại ở máy người chơi, không phải để undo.',
      'Da o tran bong ro truc tuyen. MatchSim tu chup tu doc, ban chup la day byte, MatchClient cat giu. La bien the vi no de dong bo mang, khong phai de hoan tac.',
      'Dạ trong bóng rổ trực tuyến, MatchSim đóng vai bạn với tấm ảnh, MatchClient đóng vai Nam giữ hộp. Cái hộp là dãy số, gọi là dãy byte. Nhóm em ghi biến thể vì chụp máy này mà mở ở máy khác.',
    ],
    bad: [
      'Dạ ở chỗ lưu game, khi người chơi thoát ra thì AccountStore cất điểm với nhiệm vụ xuống máy, vào lại thì đọc lên.',
      'Dạ Memento có ở trong game của em, chỗ trận đấu, có Originator, Memento với Caretaker đầy đủ, nhóm em làm đúng chuẩn ạ.',
      'Ở bóng rổ online, MatchClient là Originator tự chụp trận đấu thành dãy byte, MatchSim là Caretaker chỉ giữ thôi ạ, để đồng bộ hai máy.',
    ],
  },
  'mem-v2': {
    good: [
      'Dạ Memento thì cất tình trạng lúc trước, muốn quay lại thì lấy bản chụp ra. Còn Command thì nhớ việc đã làm, muốn quay lại thì làm ngược việc đó. Cái nào không làm ngược được như làm mờ ảnh thì em dùng Memento.',
      'Memento giống cái hộp, trong đó là tấm ảnh lúc chưa sửa. Command giống sổ chi tiêu, mỗi dòng ghi một việc. Memento tốn bộ nhớ hơn vì chép cả cục.',
      'Memento là chụp ảnh lại tình trạng trước khi sửa, còn Command thì lưu hành động. Command nhẹ hơn, Memento tốn bộ nhớ.',
      'Dạ khác ở thứ được cất: một bên là tình trạng của object, một bên là thao tác. Cộng 5 thì trừ 5 là dùng Command, còn làm mờ ảnh thì dùng Memento.',
      'Da command ghi lai minh da lam gi, roi lam nguoc lai. Memento thi luu nguyen trang thai cu, can thi tra lai y nhu vay. Memento ton bo nho hon nen viec nao de dao nguoc thi em xai command.',
      'Khác với Command, Memento không quan tâm mình đã làm gì, nó chỉ giữ tình trạng lúc đó thôi. Command thì ghi từng thao tác, undo bằng cách làm ngược lại. Việc dễ ngược thì Command cho nhẹ.',
      'Dạ cả hai đều undo được ạ. Memento là trả về đúng bản đã chụp, Command là tờ phiếu ghi việc tăng sáng kèm số cũ, hoàn tác thì đặt lại số cũ. Ảnh to mà chụp hoài thì tốn RAM.',
    ],
    bad: [
      'Memento cất việc đã làm, muốn hoàn tác thì làm ngược. Command cất tình trạng lúc trước, muốn hoàn tác thì trả lại bản chụp, tốn bộ nhớ hơn.',
      'Command lưu trạng thái của object, Memento ghi lại thao tác để làm ngược lại.',
      'Dạ Memento thì ghi từng thao tác rồi trừ lại, còn Command thì giữ nguyên tấm ảnh cũ trong hộp, nên Command tốn bộ nhớ hơn.',
      'Command chụp lại toàn bộ object trước khi sửa. Ngược lại, Memento chỉ nhớ mình đã làm gì, giống sổ chi tiêu, nên nhẹ hơn.',
      'Khác với Memento, Command cất tình trạng lúc trước vào hộp kín. Memento thì là tờ phiếu, làm xong cất lại để làm ngược.',
      'Memento thi nho viec da lam roi lam nguoc lai, con Command thi luu tinh trang cu, can thi tra lai ban chup.',
      'Dạ hai cái giống nhau, đều là undo thôi ạ, thích cái nào thì dùng cái đó, em thấy Memento dễ hơn.',
    ],
  },
  'mem-v7': {
    good: [
      'Dạ cả hai đều đúng ạ, vì nói hai chuyện khác nhau. Tài liệu nói về lưu tiến trình xuống máy người chơi, cái đó tụi em không làm. Báo cáo nói về trận bóng rổ online, và cũng ghi là biến thể thôi.',
      'Không mâu thuẫn đâu thầy. Cái kia là chuyện save game, còn cái này là chụp trận đấu gửi qua mạng. Với lại lúc code tụi em chỉ gọi là snapshot, sau này viết báo cáo mới nhận ra nó giống Memento.',
      'Dạ tài liệu đúng mà báo cáo cũng đúng. Game không lưu file trên máy nên tài liệu ghi không dùng. Còn trận đấu trực tuyến thì có tự chụp tự đọc, nhưng chỉ là biến thể vì không có class riêng.',
      'Da hai cau noi ve hai tinh nang khac nhau. Tai lieu noi luu tien trinh tren may, bao cao noi tran dau qua mang. Nhom em ghi la bien the chu khong phai chuan.',
    ],
    bad: [
      'Dạ chắc báo cáo ghi nhầm, game em không có dùng Memento ạ, để em sửa lại báo cáo.',
      'Dạ tài liệu viết sai rồi, tụi em có dùng Memento đầy đủ, thầy cứ tin báo cáo.',
      'Dạ em cũng không rõ, chắc bạn khác trong nhóm viết phần đó.',
    ],
  },
};
