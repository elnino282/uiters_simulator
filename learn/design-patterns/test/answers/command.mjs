// Câu trả lời kiểu sinh viên cho năm câu cốt lõi của bài Command. good phải từ 7 điểm, bad phải dưới 7.
export default {
  'cmd-v1': {
    good: [
      "Mỗi lần có người nhờ làm gì thì mình viết lại thành một tờ giấy, trong code là một object. Có giấy thì xếp hàng, làm sau hay hoàn tác được. Người giữ giấy không cần biết ai làm việc thật.",
      'Dạ, Command là mình ghi mỗi yêu cầu ra thành một tờ phiếu, tức là một object á thầy. Người giữ phiếu chỉ nói làm đi thôi, chứ không cần biết trong phiếu ghi gì. Có phiếu rồi thì cất lại được, lát nữa muốn trả lại cũng được.',
      'Ờ bình thường gọi hàm xong là mất luôn. Command thì biến cái lời gọi đó thành object để giữ lại, rồi sau này hoàn tác hay xếp hàng được. Invoker chỉ việc gọi execute thôi, còn làm thật là Receiver ạ.',
      'da command la bien yeu cau thanh mot object, goi la lenh. invoker giu lenh va bao no chay, khong can biet lenh lam gi. nho vay minh cat lai duoc de undo hoac chay sau a',
      'Em hiểu là thay vì nói miệng thì viết ra giấy. Mỗi việc cần làm là một tờ phiếu riêng. Bạn Nam giữ chồng phiếu, không biết bên trong là gì, chỉ kêu làm hoặc kêu trả lại. Khách đổi ý thì lấy tờ trên cùng ra.',
      'Dạ Command là đóng gói một việc vào một class, có hàm execute. Nơi bấm nút với nơi làm thật không dính nhau. Làm xong vẫn còn giữ lệnh nên quay lại được.',
      'Thưa thầy, lời nói thì bay mất, còn phiếu thì còn. Command biến lời gọi hàm thành phiếu như vậy. Người cầm phiếu không cần biết cách chỉnh ảnh. Em có thể để phiếu đó lát làm, hoặc làm ngược lại.',
      'Dạ thưa thầy em nghĩ là nó ghi lại yêu cầu thành phiếu. Bạn giữ phiếu thì chỉ bảo phiếu chạy thôi, còn sửa thật là ở bức ảnh. Nhờ giữ phiếu nên khách đổi ý thì mình bỏ được việc vừa làm.',
    ],
    bad: [
      'Command là có nhiều cách làm cho cùng một việc, mỗi cách để trong một class riêng, lúc chạy muốn đổi cách nào thì đổi, nơi gọi không cần biết đang dùng cách nào ạ.',
      'Command là chụp lại trạng thái của object rồi cất bản chụp đi, muốn hoàn tác thì lấy bản chụp đó ra khôi phục, người cất không cần biết bên trong có gì.',
      'Command là một object báo tin cho nhiều nơi cùng lúc, ai đăng ký thì được gọi, nơi báo không cần biết có những ai nghe.',
      'Command là pattern dùng để ra lệnh cho chương trình, giúp code gọn hơn, dễ bảo trì và dễ mở rộng hơn ạ.',
      'Dạ Command là khi bấm nút thì gọi thẳng hàm của bức ảnh luôn cho nhanh, làm xong là thôi ạ.',
    ],
  },
  'cmd-v9': {
    good: [
      'Dạ vì bóng rổ chơi qua mạng, nên thao tác phải ghi ra phiếu thì mới đánh số rồi gửi lên server được. Nếu bấm phím mà gọi thẳng hàm nhảy thì chạy xong là mất, không còn gì để gửi. Với lại đối thủ là máy thì cũng viết phiếu y như người.',
      'Ờ, tại chơi online phải gửi cái mình bấm lên máy chủ, rồi nó xếp hàng chờ tới lượt. Không có phiếu thì bấm xong mất tiêu. Có phiếu thì người hay máy chơi gì trận đấu cũng đọc giống nhau.',
      'da vi choi qua mang can gui thao tac di va xep hang. neu goi ham nhay luon thi chay xong la mat, khong con gi de gui. nguoi hay may dieu khien deu ra cung mot loai phieu intent',
      'Em dùng để lưu lại thao tác của người chơi thành Intent rồi gửi đi ạ. Nếu không dùng thì phím bấm dính luôn vào hàm nhảy, đối thủ do máy đánh lại phải viết kiểu khác, mà cũng chẳng có gì để gửi cho server.',
      'Thì giống nhắn tin thay vì nói miệng đó thầy. Nhắn thì tin còn đó, gửi qua server được, xếp thứ tự được. Nói miệng, tức là gọi hàm trực tiếp, thì nói xong là hết. Con bot cũng nhắn cùng kiểu tin đó.',
    ],
    bad: [
      'Dạ em dùng Command để người chơi hoàn tác được cú ném, bấm sai thì quay lại ạ. Không dùng thì code khó đọc.',
      'Tại vì Command là pattern hay dùng trong game, giúp code sạch và dễ mở rộng, nếu không dùng thì code sẽ rối và khó bảo trì hơn.',
      'Vì mỗi cú ném có nhiều công thức tính điểm khác nhau nên em tách ra từng class, sau này đổi luật cho dễ.',
    ],
  },
  'cmd-v3': {
    good: [
      'Dạ ở trận bóng rổ 1v1. Phiếu là Intent, ghi chạy hướng nào với giữ nút gì. ServerMatch xếp hàng phiếu nên là Invoker, MatchSim đọc phiếu nên là Receiver. Nhóm em chỉ dùng một phần thôi vì phiếu không có execute.',
      'Trong bóng rổ ạ. Mỗi nhịp bấm gì thì ghi thành cái Intent. Lúc chơi mạng thì match client gửi lên, server match xếp hàng, xong match sim đọc rồi cho nhân vật chạy nhảy. Nhưng mà chưa đủ Command, tại nó chỉ ghi dữ liệu, không hoàn tác được.',
      'da o tran bong ro. lenh la intent, invoker la servermatch, receiver la matchsim. moi ap dung mot phan vi intent khong co execute voi khong co undo',
      'Dạ em dùng ở phần điều khiển trong trận bóng rổ, class Intent là tờ phiếu. Người giữ phiếu như bạn Nam là ServerMatch. Còn bức ảnh thì trong game là trận đấu, MatchSim. Khác cái là phiếu của game không tự chạy được.',
      'Ở bóng rổ thầy. Intent là lệnh, MatchSim là nơi làm thật. Cái này chỉ là một phần Command, nó không có hàm execute.',
    ],
    bad: [
      'Dạ em dùng Command ở nút tăng sáng, BrightenCommand là lệnh, EditHistory là Invoker, Photo là Receiver, có đủ execute và undo.',
      'Em dùng Command ở phần nhiệm vụ, QuestTracker là lệnh, nó nhận signal rồi cập nhật tiến độ, áp dụng đầy đủ luôn ạ.',
      'Dạ ở trận bóng rổ, MatchSim là Invoker, Intent là Receiver, và Intent có execute đầy đủ ạ.',
    ],
  },
  'cmd-v2': {
    good: [
      "Strategy để đổi cách này lấy cách khác. Command để cất việc lại, làm sau, xếp hàng hoặc hoàn tác.",
      'Dạ Command là nói làm việc gì, còn Strategy là nói làm bằng cách nào. Ví dụ tăng sáng ảnh thêm 10 là một việc, còn đi học bằng xe buýt hay xe máy là cách làm. Phiếu Command làm xong vẫn cất lại được.',
      'Ờ thì hai cái nhìn code giống nhau á. Command thì nó như tờ phiếu, ghi cái việc mình muốn làm, xong cất đi để lát hoàn tác. Còn Strategy thì có nhiều cách, mình chọn một cách, kiểu như nay mưa thì đi xe buýt.',
      'command la mot viec can lam, lam xong cat lai duoc de undo. con strategy la mot cach lam, nhieu cach thay nhau cho cung mot viec',
      'Strategy thì mình quan tâm làm như thế nào, có mấy cách đổi qua đổi lại. Command thì khác, nó giữ một yêu cầu, làm ngay hay để sau cũng được, rồi còn trả lại được nữa.',
      'Khác với Strategy, Command ghi lại một yêu cầu cụ thể để xếp hàng hoặc hoàn tác. Strategy không lưu việc gì hết, nó chỉ là các cách khác nhau để ra cùng một kết quả.',
      'Em hỏi object đó nói làm gì hay làm kiểu nào. Command là làm gì, giống phiếu chỉnh ảnh, giữ lại được. Strategy là làm kiểu nào, giống chọn xe đi học.',
    ],
    bad: [
      "Command noi lam bang cach nao. Strategy noi lam viec gi.",
      'Command là gói một cách làm, có nhiều cách thay nhau cho cùng một việc. Strategy là gói một việc cần làm để cất lại rồi hoàn tác.',
      'Command thì nói làm thế nào, còn Strategy thì nói làm gì. Strategy cất lại được để hoàn tác.',
      'Khác với Strategy, Command là có nhiều cách làm, hôm nay dùng cách này mai đổi cách khác. Strategy thì giống tờ phiếu, làm xong cất lại để trả lại được.',
      'Strategy là mỗi yêu cầu thành một object để xếp hàng với undo. Ngược lại, Command là chọn một trong nhiều thuật toán.',
      'Dạ Strategy như tờ phiếu ghi việc cần làm, còn Command như chọn đi xe buýt hay xe máy tới trường.',
      'command la cach lam, nhieu cach doi qua lai, con strategy la viec can lam, cat lai de hoan tac',
      'Dạ hai cái này giống nhau, đều tách ra class riêng và có interface, chỉ khác tên thôi ạ.',
    ],
  },
  'cmd-v7': {
    good: [
      'Dạ thầy nói đúng, phiếu này chưa phải Command đầy đủ, nó gần giống DTO. Nên tụi em chỉ ghi là áp dụng một phần. Cái tụi em giữ được là thao tác thành một object, đánh số rồi xếp hàng được. Còn làm gì thì MatchSim tự đọc rồi quyết định.',
      'Vâng đúng là thiếu execute ạ. Nhưng mà bấm nút không chạy liền, nó thành phiếu rồi nằm chờ trong hàng của server, tới lượt mới chạy. Ý đó là của Command. Em không dám nói là làm đủ.',
      'da dung la no chi la goi du lieu, em chi nhan mot phan thoi. nhung thao tac duoc ghi thanh object, danh so, xep hang o server. viec that thi matchsim lam',
      'Em công nhận chỗ đó thầy. Phiếu của em chỉ ghi dữ liệu, không tự làm được gì. Em gọi Command là vì cái ý ghi yêu cầu ra phiếu để cất lại, gửi đi, lát nữa mới làm.',
    ],
    bad: [
      'Dạ không ạ, Intent vẫn là Command đầy đủ, vì nó có hàm encode để chạy lệnh rồi, thầy xem lại giúp em.',
      'Dạ tại trong báo cáo nhóm em ghi là Command nên em gọi là Command, với lại đặt tên vậy cho dễ hiểu ạ.',
    ],
  },
};
