// Câu trả lời kiểu sinh viên cho năm câu cốt lõi: `good` phải từ 7 điểm, `bad` phải dưới 7.
export default {
  'sta-v1': {
    good: [
      'Dạ State là khi cùng một nút mà lúc này máy làm thế này, lúc khác làm thế khác. Mỗi trạng thái mình viết thành một class riêng. Cái máy giữ một thẻ, ai bấm gì thì nó hỏi thẻ đó.',
      'Dạ ví dụ máy giặt đi ạ, đang nghỉ bấm Start thì chạy, đang giặt bấm Start thì dừng. Thay vì hàm nào cũng if, em tách từng trạng thái ra class riêng, máy chỉ giữ một cái rồi nhờ nó xử lý.',
      'da state la mot object phan ung khac nhau tuy trang thai, moi trang thai la mot class theo chung interface, object giu trang thai hien tai roi nho no lam',
      'Ờ thì nếu không có State thì chỗ nào cũng phải hỏi đang ở trạng thái nào. State gom mỗi trạng thái vào một class, giống mỗi lúc một tấm thẻ. Muốn chuyển trạng thái thì đổi thẻ khác thôi ạ.',
      'Dạ là mỗi trạng thái của đối tượng được đóng thành một lớp. Context không tự xử lý mà giao cho cái trạng thái đang giữ, nên đối tượng trông như đổi cách cư xử khi trạng thái đổi.',
      'Ví dụ máy giặt, bấm Start lúc nghỉ thì chạy, lúc giặt thì dừng. Mình tách từng trạng thái ra class riêng, máy giặt chỉ giữ một cái rồi nhờ nó xử lý.',
    ],
    bad: [
      'State là có nhiều cách làm cho một việc, mỗi cách một class, context giữ một cái và client chọn cái nào thì dùng cái đó.',
      'Dạ State là mình có nhiều thuật toán, viết if dài quá nên tách mỗi thuật toán ra một class riêng, context giữ interface rồi bên ngoài muốn dùng cái nào thì truyền vào.',
      'State là chụp lại trạng thái của object để lúc nào cần thì khôi phục lại như cũ, giống như nút undo ấy ạ.',
      'Dạ khi trạng thái của một object thay đổi thì nó báo cho tất cả các object khác đã đăng ký để tụi nó tự cập nhật theo.',
      'State là một pattern rất hay dùng, nó giúp quản lý trạng thái cho dễ, code gọn và dễ mở rộng hơn ạ.',
    ],
  },
  'sta-v9': {
    good: [
      'Dạ tại cùng một phím đi mà lúc dạo thì nhân vật đi, lúc nói chuyện thì phải đứng yên. Nếu mỗi màn hình tự khóa thì cái đóng trước sẽ mở khóa trong khi cái kia còn mở. Nên em để một chỗ giữ chế độ thôi.',
      'Vì game phản ứng tùy đang ở chế độ nào ạ. Không dùng thì bản đồ với hội thoại giành nhau khóa nhân vật, đóng bản đồ là nhân vật chạy đi mất dù đang nói chuyện. Dùng rồi thì màn hình nào muốn mở cũng phải xin ModeController.',
      'da vi dang noi chuyen thi khong duoc di, con di dao thi duoc di. neu khong co thi moi man hinh tu khoa tu mo, dong cai nay la mo khoa luon ca khi cai kia chua dong. gio chi mot noi giu che do',
      'Ờm, nếu không dùng thì em phải có biến đang mở bản đồ, biến đang mở menu, nhiều biến quá quên một cái là sai, nhân vật đi được dưới menu. Dùng ý tưởng State thì mỗi lúc chỉ có một chế độ, bấm phím thì tùy chế độ mà làm.',
    ],
    bad: [
      'Dạ vì State là pattern chuẩn, dùng thì code sạch hơn, dễ bảo trì, dễ mở rộng về sau và giảng viên cũng khuyên dùng ạ.',
      'Dạ em dùng State để lưu lại trạng thái của nhân vật, lỡ thoát game thì vào lại vẫn còn đúng chỗ cũ.',
      'Vì mỗi chế độ là một thuật toán khác nhau, người chơi thích cái nào thì chọn cái đó, sau này thêm thuật toán mới cho dễ.',
    ],
  },
  'sta-v3': {
    good: [
      'Dạ ở cái chế độ điều khiển của người chơi. ModeController nhớ đang ở chế độ nào với giữ luật chuyển. Các trạng thái thì nằm trong enum, không có class riêng. Đổi chế độ thì GameplayRoot khóa hoặc mở nhân vật ạ.',
      'Phần khóa nhân vật khi mở bản đồ hay nói chuyện á thầy. Máy giặt là ModeController, mấy cái thẻ thì chỉ là tên trong enum Mode thôi, còn GameplayRoot là chỗ cho nhân vật đứng yên hay đi. Nên nó là biến thể.',
      'o che do dieu khien a, context la modecontroller, trang thai la enum mode chu khong phai class, gameplayroot thi khoa nhan vat lai',
      'Dạ lúc đi dạo thì được đi, còn nói chuyện hay mở menu thì không được đi. Cái mode controller giữ chế độ hiện tại, chế độ là mấy cái tên enum chứ không có class cho từng cái, nên khác State chuẩn.',
    ],
    bad: [
      'Dạ State nằm ở chế độ của người chơi, Context là GameplayRoot, còn mỗi chế độ là một class riêng như ExploreState với MenuState, mỗi class tự khóa nhân vật.',
      'Dạ ở phần tính điểm minigame, mỗi trò có cách tính điểm riêng, server giữ một cái rồi gọi nó tính.',
    ],
  },
  'sta-v2': {
    good: [
      "Strategy không dẫn sang nhau, còn State có luật chuyển trạng thái, đang giặt thì có thể sang tạm dừng.",
      "State có luật chuyển từ cái này sang cái kia, Strategy không có, người ngoài chọn.",
      'Dạ khác mục đích ạ. State thì có luật chuyển, máy đang nghỉ bấm Start thì sang đang giặt. Còn Strategy thì bên ngoài chọn một cách làm, mấy cách làm không biết nhau.',
      'Code thì giống nhau nhưng State nó tự chuyển từ trạng thái này sang trạng thái kia, người dùng không chọn. Strategy thì như thu ngân chọn kiểu giá, giá thành viên với giá giờ vàng không liên quan gì nhau.',
      'state co luat tu trang thai nay sang trang thai kia con strategy thi client chon thuat toan, cac thuat toan doc lap voi nhau',
      'Em hay hỏi là có luật đang ở A thì được sang B không. Có thì là State, giống đèn giao thông. Không có mà mình tự chọn cách làm thì là Strategy.',
      'Dạ Strategy là mình chọn cách làm từ bên ngoài, chọn xong nó cứ vậy. State thì khác, tới lúc nó tự đổi sang trạng thái khác theo luật, như máy giặt giặt xong thì nghỉ.',
      'Khác với Strategy, State không để bên ngoài chọn mà có luật chuyển sang trạng thái kế. Strategy thì các cách làm độc lập, client chọn.',
      'Dạ Strategy thì bên ngoài chọn, không có chuyện tự chuyển từ trạng thái này sang trạng thái kia. Cái đó là State mới có luật.',
      'Dạ State nó giống thẻ của máy giặt, xong thẻ này thì sang thẻ kia. Còn Strategy giống thẻ tính tiền, thu ngân cắm thẻ nào thì tính theo thẻ đó.',
      'Dạ State không do người dùng chọn, máy tự đổi thẻ. Strategy thì người dùng tự chọn thẻ, không có chuyện thẻ này tự đổi sang thẻ kia.',
      'Có luật “đang ở A thì được sang B” không? Có là State. Không có, bên ngoài tự chọn, là Strategy.',
    ],
    bad: [
      'Dạ State thì bên ngoài chọn cách làm, các cách làm không biết nhau, còn Strategy thì có luật tự chuyển từ trạng thái này sang trạng thái kia.',
      'Khác mục đích ạ. State là bên ngoài chọn cách làm, các cách làm độc lập. Strategy có luật chuyển từ trạng thái này sang trạng thái kia.',
      'Strategy giống máy giặt, đang nghỉ bấm nút thì sang đang giặt. Ngược lại, State giống thu ngân chọn kiểu giá, các kiểu giá không biết nhau.',
      'Khác với Strategy, State do client chọn một thuật toán, các thuật toán độc lập với nhau, không tự đổi.',
      'Với State người dùng chọn cách làm họ thích, với Strategy đối tượng tự đổi theo tình huống.',
      'Điểm khác là State thì người ta cắm thẻ nào thì dùng thẻ đó, còn Strategy thì đang ở thẻ này sẽ nhảy sang thẻ kia theo luật.',
      'Khác với State, Strategy tự chuyển sang trạng thái tiếp theo, còn State thì mình chọn từ ngoài.',
      'Dạ hai cái gần như nhau, State nhiều class hơn còn Strategy ít class hơn, State khó hơn một chút ạ.',
    ],
  },
  'sta-v7': {
    good: [
      'Dạ thầy nói đúng, đây không phải State chuẩn, nó thiếu class cho từng trạng thái. Nhưng vẫn có một nơi giữ chế độ và có luật chuyển. Mấy chế độ chỉ khác khóa hay mở nhân vật nên viết sáu class thì thừa ạ.',
      'Dạ em nhận đây chỉ là biến thể thôi ạ. Nhóm lấy ý tưởng của State là game phản ứng theo chế độ. Tụi em không viết class vì mỗi chế độ chỉ có bật với tắt di chuyển, class sẽ trống trơn.',
      'da dung la khong co class cho tung trang thai nen em goi la bien the. van giu y chinh la moi luc mot che do, co luat chuyen. sau class thi thua vi chi khac khoa hay mo',
      'Ờ dạ đúng là thiếu thẻ, chế độ chỉ là cái tên. Phần giống State là ModeController giữ đúng một chế độ, chỉ từ đi lại mới sang được cái khác. Tại các chế độ ít việc quá nên dùng enum cho gọn.',
    ],
    bad: [
      'Dạ đây vẫn là State đầy đủ ạ, vì enum cũng là class, mỗi giá trị là một trạng thái nên đúng chuẩn rồi thầy.',
      'Dạ nhóm em dùng enum vì nó nhanh với dễ viết, chắc vậy cũng được ạ, game vẫn chạy bình thường.',
    ],
  },
};
