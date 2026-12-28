// Câu trả lời kiểu sinh viên cho năm câu cốt lõi của bài Observer. Viết trước khi chỉnh từ khóa chấm.
export default {
  'obs-v1': {
    good: [
      'Observer là khi một nơi có tin mới thì báo cho tất cả những ai đã đăng ký. Nơi phát tin giữ một danh sách, ai cần thì vào, hết cần thì ra. Nó không cần biết những người đó là ai.',
      'Observer giống như kênh YouTube, có video mới thì mọi người bấm theo dõi đều nhận thông báo. Chủ kênh không biết họ là ai. Ai không thích thì bỏ theo dõi.',
      'Dạ nó giống trang đơn hàng ấy ạ, đơn vừa đổi là khách với chủ shop đều được báo. Ai muốn nghe thì bấm theo dõi, hết cần thì bỏ. Trang đơn hàng không quan tâm họ làm gì với tin đó.',
      'Da observer la mot thang thay doi thi nhieu thang khac duoc bao. May thang do tu dang ky vao danh sach. Them mot thang moi thi khong phai sua thang phat tin.',
      'Ờ thì em hiểu là một cái thay đổi thì mấy cái khác phải biết. Thay vì gọi từng cái thì nó giữ một danh sách rồi báo một lượt. Ai vô danh sách cũng được, nó không cần biết là ai.',
    ],
    bad: [
      'Observer là có một người đứng giữa, ai xong việc thì báo cho người đó, rồi người đó quyết định ai làm gì tiếp theo, giống trưởng nhóm bài tập lớn.',
      'Observer là một việc có nhiều cách làm, mỗi cách để trong một class riêng, cần cách nào thì gắn cách đó vào, thêm cách mới không phải sửa cách cũ.',
      'Dạ Observer là mấy bên nghe cứ vài phút lại chạy tới hỏi nơi có tin một lần, xem có gì mới không, có thì tự cập nhật.',
      'Observer giúp code gọn hơn, dễ bảo trì, các class làm việc với nhau tốt hơn nên nhóm em dùng nó trong game ạ.',
    ],
  },
  'obs-v9': {
    good: [
      'Vì xong một bước nhiệm vụ thì thẻ nhiệm vụ và mũi tên đều phải đổi. Nếu không dùng thì QuestTracker phải gọi thẳng từng cái, thêm một cái là phải sửa luật nhiệm vụ. Dùng rồi thì nó chỉ báo tin.',
      'Không dùng thì luật nhiệm vụ bị dính với giao diện, server không xài lại được. Dùng Observer thì QuestTracker chỉ báo tin, còn thẻ nhiệm vụ với mũi tên tự nghe rồi tự đổi.',
      'Dạ tại vì xong một bước thì thẻ nhiệm vụ đổi chữ, mũi tên cũng đổi chỗ. Nếu để QuestTracker gọi từng cái thì mai thêm cái nữa lại phải vô sửa nó. Giờ nó báo một tiếng là xong, ai cần thì nghe.',
      'Vi lam xong mot buoc thi nhieu cho tren man hinh phai doi theo a. Khong dung thi thang QuestTracker phai goi thang tung cho, them cho nao la phai sua no. Co Observer thi no chi bao tin thoi.',
      'Em nghĩ là để luật nhiệm vụ khỏi phải nhớ hết mấy thứ trên màn hình. Không có Observer thì nó phải gọi cái thẻ, rồi gọi mũi tên, gọi cả âm thanh, quên một cái là lỗi. Có rồi thì muốn thêm bớt gì cũng không đụng tới nó.',
    ],
    bad: [
      'Dạ nhóm em dùng Observer để game chạy nhanh hơn và code đẹp hơn, nếu không dùng thì game sẽ bị chậm với khó bảo trì.',
      'Vì cần một nơi đứng giữa ra lệnh cho thẻ nhiệm vụ và mũi tên làm gì tiếp theo, không có nơi đó thì tụi nó gọi chéo nhau.',
      'Vì Observer là pattern phổ biến, thầy cô hay khuyên dùng. Không dùng thì code sẽ rối, dùng rồi thì dễ mở rộng hơn ạ.',
    ],
  },
  'obs-v3': {
    good: [
      'Dạ ở phần nhiệm vụ. QuestTracker phát tin bằng signal, QuestHud đổi thẻ, GuidanceWiring đổi mũi tên. Họ đăng ký bằng connect, còn GameplayRoot thì tạo QuestTracker.',
      'Phần nhiệm vụ ạ. Quest tracker là nơi phát tin, xong một bước là nó rung chuông. Cái thẻ nhiệm vụ với mũi tên chỉ đường nghe được thì đổi theo. Muốn nghe thì gọi connect.',
      'Trong game, nói chuyện với bảo vệ xong thì nhiệm vụ qua bước mới. QuestTracker phát signal, thẻ nhiệm vụ với mũi tên nghe rồi tự đổi.',
      'Da o phan bao tien do nhiem vu. QuestTracker la thang phat tin, QuestHud voi GuidanceWiring la hai thang nghe. Tui no tu dang ky bang lenh connect a.',
      'Observer nằm ở chỗ nhiệm vụ, thằng phát là QuestTracker, nó emit signal. Bên nghe thì có HUD đổi chữ trên thẻ, với cái guidance lo mũi tên.',
    ],
    bad: [
      'Dạ ở phần nhiệm vụ, QuestHud là nơi phát tin, nó báo cho QuestTracker với GuidanceWiring bằng signal để tụi nó cập nhật.',
      'Observer dùng ở phần tính điểm bóng rổ, mỗi chế độ chơi có một cách tính điểm riêng, trọng tài gọi class tương ứng ạ.',
      'Dạ nhóm em dùng Observer ở nhiều chỗ trong game, mấy cái signal của Godot đều là Observer hết ạ.',
    ],
  },
  'obs-v2': {
    good: [
      "Observer thì đơn hàng đổi, trang web báo cho mọi người đang theo dõi. Mediator thì giống trưởng nhóm, ai xong thì báo, trưởng nhóm quyết định ai làm gì tiếp theo.",
      'Observer thì một thằng phát, nhiều thằng nghe, nghe xong tự làm việc của mình. Còn Mediator thì có một thằng đứng giữa quyết định ai làm gì tiếp theo.',
      'Bên Observer mỗi bên nhận tự quyết định, còn bên Mediator thì người trung gian quyết định thay.',
      'Observer chỉ báo tin một chiều, nghe xong ai lo việc nấy. Mediator thì có một người đứng giữa quyết định ai làm gì tiếp theo. Hai cái hay đi chung.',
      'Observer chi bao tin thoi, ai nghe thi tu lo viec cua minh. Con Mediator giong truong nhom, moi nguoi bao cho no roi no bao ai lam gi tiep.',
      'Dạ khác ở chỗ có ai ra quyết định không. Mediator thì có, như trưởng nhóm bài tập lớn. Observer thì không, trang đơn hàng báo xong là khách tự đọc, chủ shop tự ghi bảng.',
      'Mediator như trưởng nhóm, nghe mọi người báo rồi phân việc. Observer như cái trang đơn hàng, báo cho ai đang theo dõi rồi thôi, không bảo ai phải làm gì hết.',
      'Khác với Mediator, Observer chỉ báo tin một chiều, không ai ra lệnh cho ai. Mediator thì đứng giữa và quyết định bước tiếp theo.',
      'Observer thì báo tin cho nhiều bên rồi mỗi bên tự lo. Mediator nghe các bên bằng Observer, rồi nó quyết định ai làm gì tiếp theo.',
    ],
    bad: [
      'Observer đứng giữa các bên, giữ luật và quyết định ai làm gì tiếp theo. Mediator thì chỉ phát tin một chiều cho nhiều bên, ai nghe thì tự lo.',
      'Mediator thì một nơi báo tin cho nhiều bên, nghe xong mỗi bên tự lo, còn Observer thì có trưởng nhóm quyết định ai làm gì tiếp.',
      'Observer là trưởng nhóm, nghe mọi người báo rồi phân việc. Ngược lại, Mediator chỉ báo tin cho ai đã theo dõi, báo xong là thôi.',
      'Khác với Observer, Mediator chỉ báo tin một chiều rồi ai nghe thì tự lo. Observer mới là người ra quyết định bước tiếp theo.',
      'Khác với Mediator, Observer có một người ở giữa điều phối mọi người. Còn Mediator thì giống kênh YouTube, ai theo dõi thì nhận tin.',
      'Observer thi co nguoi dung giua chi huy, con Mediator thi bao tin mot chieu, nghe xong ai lo viec nay.',
      'Hai cái gần giống nhau, đều giúp các đối tượng không gọi thẳng nhau, chỉ khác tên gọi với cách viết code thôi ạ.',
    ],
  },
  'obs-v7': {
    good: [
      "Dạ vai trò vẫn đủ: QuestTracker phát, nhiều bên nghe, nó không biết ai. Signal giữ sẵn danh sách và tự gọi từng bên.",
      'Dạ thưa thầy, pattern là ở vai trò chứ không ở tên class. QuestTracker phát tin, nhiều bên nghe, và nó không biết họ là ai. Signal của Godot làm sẵn phần đăng ký với báo tin rồi, nhóm em chọn phát tin gì, lúc nào.',
      'Signal chính là Observer làm sẵn đó thầy. connect là đăng ký, disconnect là hủy, emit là báo. QuestTracker báo mà không biết ai đang nghe, nên vẫn đúng ý của pattern.',
      'Da Godot lam san co che roi nen em khong can viet lai class Subject. Quan trong la vai tro, QuestTracker phat tin con QuestHud voi GuidanceWiring nghe, no khong biet may thang do.',
      'Em thấy tên class không quan trọng ạ. Cái chính là một nơi báo, nhiều nơi nghe, nơi báo không cần biết ai nghe. Cái danh sách người nghe thì signal giữ giùm, muốn nghe thì connect.',
      'Dạ tụi em không tự viết danh sách vì signal có rồi, muốn nghe thì connect, thôi nghe thì disconnect. Nhưng đủ vai mà thầy, QuestTracker phát, còn thẻ nhiệm vụ với mũi tên nghe.',
    ],
    bad: [
      'Dạ đúng là nhóm em không áp dụng pattern nào, tụi em chỉ dùng signal có sẵn cho tiện thôi ạ, em xin nhận thiếu sót.',
      'Dạ cứ có signal là Observer rồi thầy, Godot có sẵn nên nhóm em lấy ra dùng luôn thôi ạ.',
    ],
  },
};
