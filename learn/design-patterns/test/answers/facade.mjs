// Câu trả lời kiểu sinh viên cho năm câu cốt lõi của bài Facade.
export default {
  'fac-v1': {
    good: [
      'Dạ Facade là mình đặt một class đứng trước nhiều class khác ạ. Bên ngoài chỉ nói một câu thôi, class đó lo gọi mấy class phía sau cho đúng thứ tự.',
      'Bên ngoài chỉ nói mình muốn gì. Một class đứng trước lo gọi các class phía sau, đúng thứ tự.',
      'Dạ em lấy ví dụ quầy đăng ký. Sinh viên khỏi phải chạy bốn phòng, chỉ cần nói với quầy một câu, quầy gọi từng phòng giúp. Mấy phòng đó không cần biết là có cái quầy.',
      'Giống quầy lễ tân, khách nói một câu là lễ tân lo hết. Bên trong có nhiều bộ phận nhưng khách không cần biết.',
      'da facade la mot class dung truoc mot dong class phuc tap, no cho minh mot cach goi don gian hon. ben trong no goi may class kia giup minh, can thi van goi thang duoc a',
      'Ờm, khi làm một việc mà phải gọi nhiều class, dễ quên, thì mình gom lại cho một class đứng trước. Client gọi nó một hàm là xong, nó tự giao việc xuống mấy class kia ạ.',
      'Mình có một mớ class khó xài thì viết thêm một class ở ngoài, ai cần thì gọi class đó thôi, nó sẽ gọi mấy cái bên trong theo đúng thứ tự.',
      'Facade giống mặt tiền ạ. Nó che mấy hệ con rắc rối ở phía sau bằng một giao diện dễ gọi. Nhưng nó không cấm, ai cần thì vẫn vào thẳng hệ con.',
    ],
    bad: [
      'Dạ là có một người đứng giữa, các class trong nhóm có gì thay đổi thì báo cho người đó, rồi người đó bảo class khác làm tiếp, để tụi nó khỏi gọi nhau.',
      'Dạ là nhiều class báo tin cho một class đứng giữa để nó điều phối, nhờ vậy nhiều class khỏi biết nhau, code đơn giản hơn.',
      'Dạ nó là một class đổi giao diện của class có sẵn cho khớp với cái mà Client đang chờ, giống cục chuyển ổ cắm vậy ạ.',
      'Facade là mình có nhiều cách làm thay nhau cho một việc, mỗi cách để vào một class rồi lúc chạy thì chọn cách nào cũng được.',
      'Khi một đối tượng thay đổi thì nó báo cho tất cả những đối tượng đã đăng ký với nó để cập nhật theo ạ.',
      'Dạ Facade là một pattern rất hay, giúp code sạch và dễ bảo trì hơn, nhóm em có dùng trong game và thấy hiệu quả ạ.',
    ],
  },
  'fac-v9': {
    good: [
      'Dạ vì có người rời phòng thì phải báo cả bốn bộ phận. Không dùng thì NetServer phải tự gọi từng cái, sót một cái là người đã đi vẫn giữ chỗ. Dùng rồi chỉ gọi một dòng thôi ạ.',
      'Tại vì phía sau có bóng rổ, cầu lông, bida với phòng chờ. Nếu server gọi lẻ từng đứa thì thế nào cũng có lúc quên. Có cái hub thì chỉ nói với hub một câu, nó báo hết.',
      'da vi co bon bo phan quan ly tran, ai roi phong thi phai bao het. neu khong co hub thi phai goi tung bo phan o nhieu cho, de quen lam. co hub thi goi mot dong la xong',
      'Em dùng để khỏi sót ạ. Một người thoát ra là bốn bên đều phải được báo. Mình mà tự gọi thì lỡ quên bida là cái ghế ở bàn bida bị giữ hoài. Giao cho hub thì hub báo đủ.',
      'Dạ để máy chủ khỏi phải nhớ hết các bộ phận quản lý trận. Trước đó chỗ nào cũng phải chép lại mấy lời gọi giống nhau. Giờ nó chỉ gọi hub, hub tự chia ra cho từng bên.',
    ],
    bad: [
      'Dạ em dùng để sau này dễ thay thuật toán tính điểm, mỗi môn một cách tính, không dùng thì phải viết if else dài.',
      'Vì Facade là pattern chuẩn nên dùng vào thì code đẹp hơn, dễ bảo trì, dễ mở rộng. Không dùng thì code sẽ xấu ạ.',
      'Dạ để cấm NetServer gọi vào các class bên trong cho bảo mật, không dùng thì người chơi có thể hack ạ.',
    ],
  },
  'fac-v10': {
    good: [
      "Facade giúp người bên ngoài gọi cho dễ. Mediator giúp các thành viên trong nhóm làm việc ăn khớp.",
      "Facade giống lễ tân, khách gọi một số là xong. Mediator giống trưởng nhóm, ai làm xong thì báo, trưởng nhóm giao việc tiếp.",
      'Facade thì lời gọi đi một chiều từ ngoài vào, còn Mediator thì các bên báo ngược lại cho người đứng giữa để phối hợp với nhau.',
      'Dạ Facade giống cái quầy đăng ký, sinh viên nói một câu là quầy gọi bốn phòng, mấy phòng không báo lại gì. Còn Mediator giống trưởng nhóm, ai làm xong thì báo trưởng nhóm rồi trưởng nhóm bảo bạn khác làm tiếp.',
      'Khác Mediator ở chỗ Facade chỉ giúp bên ngoài gọi cho dễ thôi ạ. Mediator là lo cho mấy class bên trong nói chuyện với nhau, tụi nó phải báo cho nó.',
      'da facade la ben ngoai goi vao cho don gian, may class ben trong khong biet co facade. con mediator thi may class ben trong bao tin cho no de no bao class khac lam',
      'Mediator thì hai chiều, các class báo tin cho nó rồi nó bảo class khác làm. Ngược lại, Facade một chiều thôi, Client gọi Facade, Facade gọi xuống hệ con.',
      'Dạ em thấy Facade không phải hai chiều như Mediator. Facade để bên ngoài gọi cho dễ. Còn Mediator là để các class bên trong phối hợp với nhau.',
      'Dạ cả hai đều đứng giữa. Mà Facade phục vụ người ở ngoài, cho người ta đỡ phải gọi nhiều. Mediator thì phục vụ mấy bên ở trong, bên này xong thì báo để bên kia làm tiếp ạ.',
    ],
    bad: [
      'Facade thì các class bên trong báo ngược lại cho nó để phối hợp với nhau, còn Mediator thì lời gọi đi một chiều từ ngoài vào cho dễ gọi.',
      'Mediator là một chiều, giúp bên ngoài gọi đơn giản hơn. Ngược lại, Facade là hai chiều, các bên báo ngược lại để phối hợp với nhau.',
      'Khác với Mediator, Facade là hai chiều, mấy class bên trong báo tin cho nó rồi nó bảo class khác làm tiếp. Mediator thì chỉ có bên ngoài gọi vào thôi.',
      'Dạ Mediator giống cái quầy đăng ký, sinh viên nói một câu là quầy gọi bốn phòng. Còn Facade giống trưởng nhóm, ai làm xong thì báo trưởng nhóm.',
      'Facade là hai chiều còn Mediator là một chiều ạ, em nhớ vậy đó thầy.',
      'mediator thi giup client goi cho don gian, cac class phia sau khong biet no. con facade thi cac ben bao lai cho no de phoi hop voi nhau',
      'Dạ hai cái khác nhau ở số lượng class ạ, Facade thì đứng trước nhiều class, còn Mediator thì ít class hơn.',
      'Dạ Facade với Mediator cũng gần giống nhau, đều có một class đứng giữa, chỉ khác cái tên với cách cài đặt thôi ạ.',
    ],
  },
  'fac-v3': {
    good: [
      'Dạ ở máy chủ, phần quản lý trận đấu. Facade là ServerMatchHub, NetServer gọi nó. Phía sau có bóng rổ, cầu lông, bida và phòng chờ chung.',
      'Facade là hub quản lý các trận ở server ạ. Người gọi là NetServer. Hệ con thì có bóng rổ, cầu lông, bida.',
      'da nhom em dung o phan tran dau online tren server. facade la server match hub, dung truoc bon bo phan la bong ro, cau long, bida, phong cho. net server la client',
      'Ở chỗ quản lý trận trên server ạ, cái class tên là ServerMatchHub. NetServer là bên gọi, ví dụ có người rời phòng thì nó gọi hub một dòng. Sau hub là bốn bộ phận, em nhớ bóng rổ với cầu lông.',
      'Dạ cái quầy trong game là match hub. Nó đứng trước ServerMatches, ServerPoolMatches với hai cái nữa, mỗi cái lo một loại trận. NetServer là Client.',
    ],
    bad: [
      'Dạ Facade là NetServer, nó đứng trước bóng rổ, cầu lông với bida, còn ServerMatchHub là Client gọi nó.',
      'Ở phần nhiệm vụ ạ, QuestTracker đứng giữa, giao diện gọi nó để cập nhật thẻ nhiệm vụ với mũi tên chỉ đường.',
      'Dạ nhóm em có dùng Facade trong game, ở phía server, giúp code gọn hơn nhiều ạ.',
    ],
  },
  'fac-v7': {
    good: [
      'Dạ thầy nói đúng, hub có nét Mediator vì các bộ phận hỏi nhau qua nó. Nhưng NetServer chỉ gọi hub một dòng cho gọn, nên với NetServer thì hub là Facade.',
      'Dạ em công nhận hub có làm việc của Mediator. Nhưng mà NetServer thì chỉ cần gọi một dòng nên với NetServer nó là Facade ạ.',
      'Dạ em nhận phần đó ạ. Một class đóng hai vai được: giữa bóng rổ, cầu lông, bida thì nó là Mediator, còn nhìn từ NetServer thì nó là Facade.',
      'da dung la co mot phan mediator, tai cac bo phan co hoi nhau qua hub. nhung ma nhin tu ben ngoai thi hub van la mot cho de goi dung truoc bon bo phan, nen em goi la facade',
      'Dạ đúng ạ, chỗ đó là việc của Mediator thật. Em gọi Facade là vì xét phía NetServer, nó khỏi phải gọi từng bộ phận, chỉ cần gọi hub. Nên hub có hai vai.',
      'Em đồng ý là có giống Mediator. Tùy mình đứng ở đâu mà nhìn. Đứng ở NetServer thì nó là cái quầy, nói một câu là xong, còn mấy bộ phận với nhau thì nó điều phối.',
    ],
    bad: [
      'Dạ không ạ, hub hoàn toàn là Facade, không phải Mediator, tại báo cáo của nhóm em ghi là Facade.',
      'Dạ đúng ạ, vậy chắc nhóm em ghi nhầm, đây là Mediator chứ không phải Facade.',
      'Dạ tại vì Facade với Mediator giống nhau nên gọi sao cũng được ạ, tụi em thấy tên Facade dễ hiểu hơn.',
    ],
  },
};
