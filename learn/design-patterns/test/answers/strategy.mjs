// Câu trả lời kiểu sinh viên cho năm câu cốt lõi của Strategy. `good` phải từ 7 điểm, `bad` phải dưới 7.
export default {
  'str-v1': {
    good: [
      'Dạ Strategy là khi một việc có nhiều cách làm thì mình tách mỗi cách ra một class riêng. Nơi dùng giữ một cách rồi nhờ nó tính giúp, muốn đổi thì đổi thẻ, không sửa quầy ạ.',
      'Ừm, nó giống cái quầy thu ngân có khe cắm thẻ. Mỗi kiểu giá là một tấm thẻ, tức là một class, thẻ nào cũng theo chung một cỡ. Quầy cắm thẻ nào thì tính theo thẻ đó.',
      'da strategy la mot viec co nhieu cach lam, moi cach de trong mot class rieng, cung theo mot interface. context giu mot cai roi goi no lam, luc chay muon doi cai khac cung duoc',
      'Thì là thay vì viết một đống if để chọn cách làm, em cho mỗi cách vào một lớp, các lớp cùng theo một interface. Context cầm một object đó rồi nhờ nó làm.',
      'Là pattern dùng khi cùng một việc mà có mấy cách làm khác nhau ạ. Em để từng cách ra class riêng, cần cách nào thì gắn cách đó vào, đang chạy vẫn thay được.',
      'Mỗi cách làm là một class, tất cả chung một interface. Context không tự tính mà nhờ object đang giữ tính giùm. Nó không có chuyện tự chuyển trạng thái như State ạ.',
    ],
    bad: [
      'Strategy dùng khi hành vi phụ thuộc trạng thái, mỗi trạng thái một class, context giữ trạng thái hiện tại và chuyển sang trạng thái khác.',
      'Strategy là khi object có nhiều trạng thái, mỗi trạng thái là một class riêng, đang ở trạng thái này thì tự chuyển sang trạng thái kia, giống máy giặt ạ.',
      'Dạ class cha viết sẵn thứ tự các bước, class con kế thừa rồi viết lại vài bước khác nhau.',
      'Dạ Strategy là một object giữ danh sách nhiều object khác, khi có thay đổi thì báo cho tất cả biết.',
      'Strategy là gói một yêu cầu thành một object, để xếp hàng hay hoàn tác lại sau ạ.',
      'Strategy là pattern giúp code dễ bảo trì, dễ mở rộng, nhóm em dùng khá nhiều trong game ạ.',
    ],
  },
  'str-v9': {
    good: [
      'Tại vì mỗi game có cách tính điểm khác nhau. Nếu viết chung thì phải if theo tên game, code dài và sửa game này ảnh hưởng game khác. Tách ra thì thêm game mới dễ hơn, chỉ cần tạo class.',
      'Dạ các minigame chấm không giống nhau, ném bóng khác piano. Không dùng thì hàm chấm điểm có một đống điều kiện, sửa bida lại hư piano. Dùng Strategy thì mỗi luật nằm riêng một lớp.',
      'Dạ vì mỗi trò tính điểm một kiểu. Dồn hết vào một file thì cả đống if, sửa bida có khi hỏng piano. Tách ra thì thêm trò mới chỉ cần viết thêm một class rồi đăng ký.',
      'tai vi moi game cham diem moi khac, neu khong dung thi phai viet if theo ten tro rat dai, sua cai nay hong cai kia. dung roi thi them tro chi viet class moi thoi a',
      'Nếu không có Strategy thì mọi luật nằm chung một chỗ, giống tờ giấy dán ở quầy, gạch xóa là nhòe luôn cái khác. Mà trò nào cũng chấm khác nhau. Nên em làm mỗi luật một tấm thẻ, có trò mới thì làm thêm thẻ.',
      'Em thấy sau này có thể thêm minigame nữa. Có class riêng thì phần lưu điểm với kiểm tra chung em khỏi sửa, còn không thì phải mở file cũ ra chèn thêm if, dễ sai mấy trò đang chạy tốt.',
    ],
    bad: [
      'Dạ vì Strategy là pattern hay, giúp code sạch và chuyên nghiệp hơn nên nhóm em chọn ạ.',
      'Dạ vì khi điểm thay đổi thì nhiều màn hình phải được báo để cập nhật, không dùng thì phải gọi từng màn hình một ạ.',
      'Vì dùng Strategy thì game chạy nhanh hơn, đỡ tốn bộ nhớ, không dùng thì server bị chậm ạ.',
    ],
  },
  'str-v3': {
    good: [
      'Dạ ở chỗ server chấm điểm minigame. ServerScores là nơi chấm, ScoreGame là kiểu chung, còn ShootoutScoreGame với PianoScoreGame là từng luật.',
      'o phan cham diem minigame a. context la serverscores, strategy la scoregame, con cu the la shootout score game cho nem bong',
      'Cái quầy là ServerScores ạ, cỡ thẻ chung là ScoreGame, mỗi tấm thẻ là một luật chấm, ví dụ luật Ném bóng, luật piano, em nhớ là PianoScoreGame.',
      'Lúc chơi xong gửi điểm lên server đó thầy. Server Scores tra bảng games ra đúng luật, luật nào cũng là con của Score Game, như PoolScoreGame của bida.',
    ],
    bad: [
      'Dạ ở phần chế độ điều khiển, ModeController là Context, các chế độ đi lại với mở bảng là Strategy ạ.',
      'Dạ Strategy nằm trong phần chấm điểm của game, có nhiều class lắm nhưng em không nhớ tên.',
      'Phần chấm điểm minigame ạ. ScoreGame là Context, còn ServerScores là một luật cụ thể, giống ShootoutScoreGame.',
    ],
  },
  'str-v2': {
    good: [
      "Strategy không dẫn sang nhau, còn State thì chuyển sang nhau được, đang giặt thì có thể chuyển sang tạm dừng.",
      'Nhìn code thì giống nhưng State có luật từ trạng thái này sang trạng thái khác, còn Strategy thì không, ai dùng thì tự chọn một cái rồi đưa vào.',
      'Dạ hai cái code giống nhau, đều giữ một object rồi nhờ nó làm, nhưng mục đích khác. Strategy thì mình chọn thẻ rồi cắm vào. State thì nó tự chuyển, như máy giặt giặt xong thì về nghỉ.',
      'strategy la ben ngoai chon cach lam, may cach do khong biet nhau. con state thi co luat chuyen tu trang thai nay sang trang thai kia',
      'Khác với State, Strategy không có luật đang ở A thì được sang B. Người dùng chọn cách nào thì chạy cách đó. State mới có luật chuyển trạng thái.',
      'State giống máy giặt, đang nghỉ bấm nút thì sang đang giặt. Còn Strategy giống quầy tính tiền, thu ngân chọn thẻ giá nào thì tính theo giá đó, thẻ thành viên không tự biến thành thẻ giờ vàng.',
      'Em hỏi một câu thôi ạ: có luật đang ở cái này thì được sang cái kia không? Có là State. Strategy thì không có luật đó, bên ngoài tự chọn.',
    ],
    bad: [
      'Strategy thì tự chuyển từ cách này sang cách khác theo luật, còn State thì client chọn một cách làm rồi đưa vào.',
      'Hai cái khác mục đích. Strategy là đối tượng tự chuyển trạng thái theo sự kiện, còn State là bên ngoài chọn một cách làm.',
      'State thì người dùng chọn thuật toán, Strategy thì có luật từ trạng thái này sang trạng thái kia, mục đích khác nhau ạ.',
      'State thì mình chọn thẻ rồi cắm vào quầy. Ngược lại, Strategy có luật chuyển từ trạng thái này sang trạng thái kia như máy giặt.',
      'Khác với State, Strategy tự chuyển từ cái này sang cái kia. State thì bên ngoài chọn cách làm, hai cái khác mục đích.',
      'Khác với Strategy, State là do người dùng chọn một cách làm, các cách không biết nhau. Còn Strategy thì đang ở A được sang B.',
      'strategy thi tu chuyen trang thai, con state thi ben ngoai chon cach lam, hai cai khac muc dich',
      'Dạ Strategy dùng interface còn State dùng abstract class, với lại State có nhiều class hơn ạ.',
    ],
  },
  'str-v7': {
    good: [
      'Dạ vẫn là Strategy ạ. GDScript không có interface nên em lấy class cha làm kiểu chung. Quan trọng là ServerScores giữ các luật rồi nhờ nó chấm, chứ ServerScores không kế thừa ScoreGame.',
      'da van la strategy a. gdscript khong co interface nen dung class cha thay the. serverscores chi giu cac luat roi nho no cham thoi, no dau co ke thua scoregame',
      'Tại vì ngôn ngữ của game không có interface thầy ạ. Cái quầy vẫn giữ thẻ rồi nhờ thẻ tính, đổi thẻ là đổi luật, nên vẫn là Strategy.',
      'Em nghĩ mình nhìn xem ai giữ ai. ServerScores để các luật trong bảng games rồi gọi đúng luật ra chấm, nó không phải con của ScoreGame. Class cha chỉ thay cho interface thôi ạ.',
    ],
    bad: [
      'Dạ thầy nói đúng ạ, ScoreGame là class cha nên đây chỉ là kế thừa bình thường, không phải Strategy.',
      'Dạ vẫn là Strategy vì báo cáo của nhóm em ghi như vậy ạ.',
      'Dạ đúng, đây là Template Method vì các class con kế thừa ScoreGame rồi viết lại vài hàm.',
    ],
  },
};
