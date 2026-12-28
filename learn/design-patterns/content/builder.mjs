const C = 'game/scripts/campus/';
const PRODUCT = 'game/scenes/campus/CampusPixelArt.tscn';

export default {
  id: 'builder',
  name: 'Builder',
  group: 'Creational',
  level: 'Biến thể',
  report: '7.2.7',
  where: 'Công cụ dựng bản đồ khuôn viên từ dữ liệu',
  allow: ['export_presets', 'tscn', 'main'],
  one: 'Giao việc tạo một đối tượng phức tạp cho một đối tượng riêng, làm qua nhiều bước, để nơi sử dụng không phải biết bên trong được lắp ra sao.',
  ask: 'Thứ này có quá nhiều phần để tạo trong một lệnh `new`. Ai lắp, và ai ra thứ tự?',

  snippets: {
    pixelBuild: { file: C + 'campus_pixel_builder.gd', start: 43, end: 51, has: 'func build(root: Node2D)', title: 'CampusPixelBuilder.build(): bước của lớp cha, rồi ba bước riêng' },
    pixelInit: { file: C + 'campus_pixel_builder.gd', start: 19, end: 21, has: 'func _init', title: 'CampusPixelBuilder._init(): nới vùng dựng ra cả khuôn viên' },
    gateBuild: { file: C + 'gate_demo_builder.gd', start: 97, end: 119, has: 'func build(root: Node2D)', title: 'GateDemoBuilder.build(): thứ tự bước nằm ngay trong hàm' },
    ensure: { file: C + 'gate_demo_builder.gd', start: 141, end: 155, has: 'func _ensure', title: '_ensure() và _clear(): dùng lại node cũ, xóa phần sinh tự động' },
    buildings: { file: C + 'campus_pixel_builder.gd', start: 54, end: 73, has: 'func _buildings', title: '_buildings(): một bước dựng, đọc dữ liệu rồi thêm node' },
    cliBuild: { file: C + 'campus_pixel_cli.gd', start: 21, end: 32, has: 'var path := CampusPixelBuilder', title: 'campus_pixel_cli.gd: mở scene có sẵn, tạo builder, gọi build()' },
    cliSave: { file: C + 'campus_pixel_cli.gd', start: 36, end: 53, has: 'GateDemoBuilder.snapshot(scene) == before', title: 'campus_pixel_cli.gd: so sánh rồi mới ghi file' },
    gateCli: { file: C + 'gate_demo_cli.gd', start: 21, end: 24, has: 'GateDemoBuilder.SCENE_PATH', title: 'gate_demo_cli.gd: dùng thẳng lớp cha cho bản demo cổng' },
    snapPaths: { file: C + 'gate_demo_builder.gd', start: 497, end: 502, has: 'World/FenceRows', title: 'snapshot(): danh sách đường dẫn được so sánh' },
    groundBuild: { file: C + 'campus_ground_v02_builder.gd', start: 79, end: 97, has: 'Returns a new scene root', title: 'CampusGroundV02Builder.build(): tạo gốc mới và trả về sản phẩm' },
    hidden: { file: 'game/scenes/main/main.tscn', start: 627, end: 633, has: 'building_07', title: 'main.tscn: tòa nhà nháp do builder tạo bị ẩn đi' },
  },

  stage1: {
    problem: {
      story: 'Một cửa hàng lắp máy tính theo yêu cầu. Máy có CPU, RAM, card đồ họa, ổ cứng, WiFi, đèn. Khách văn phòng không cần card đồ họa, khách chơi game cần gần đủ. Lập trình viên nhét hết vào một constructor sáu tham số.',
      pains: [
        'Lời gọi khó đọc. Nhìn `16, null, false, true` không biết đâu là WiFi. Đảo chỗ hai `boolean` thì máy cũng không báo lỗi.',
        'Càng nhiều linh kiện tùy chọn, constructor càng dài. Viết thêm nhiều constructor, cái sau dài hơn cái trước một tham số, thì gọi là telescoping constructor.',
        'Cần thêm bảng báo giá thì phải chép lại danh sách linh kiện. Sửa một bên, dễ quên bên kia.',
        'Tạo máy rỗng rồi gán dần từng món cũng không ổn. Máy còn dở dang vẫn có thể bị đem dùng.',
      ],
      before: `class Pc {
  Pc(String cpu, int ram, String gpu,
     int ssd, boolean wifi, boolean led) { /* … */ }
}

// Nơi bán hàng phải nhớ đúng thứ tự sáu tham số
Pc office = new Pc("i5", 16, null, 512, true, false);
Pc gaming = new Pc("i7", 32, "RTX", 1000, true, true);
// Cần thêm bảng báo giá? Chép lại cả danh sách này.`,
    },
    idea: [
      'Coi việc tạo máy là **một quá trình nhiều bước**, không phải một lệnh `new`.',
      'Interface `PcBuilder` liệt kê các bước: gắn CPU, gắn RAM, gắn card.',
      'Mỗi class builder tự quyết định làm từng bước ra sao. Nó cũng giữ phần đang làm dở.',
      'Một class khác giữ thứ tự các bước, gọi là Director. Xong hết các bước mới lấy sản phẩm ra.',
    ],
    analogy: {
      text: 'Chủ thầu gọi lần lượt: dựng tường, lắp cửa, lợp mái. Đội thợ gỗ làm ra nhà gỗ, đội thợ đá làm ra nhà đá. Trình tự gọi giống nhau, công trình khác nhau.',
      map: [['Chủ thầu, người ra trình tự', 'Director'], ['Danh sách việc mà đội nào cũng nhận', 'interface Builder'], ['Đội thợ gỗ, đội thợ đá', 'ConcreteBuilder'], ['Ngôi nhà bàn giao', 'Product']],
    },
    after: `interface PcBuilder {                    // Builder
  void cpu(String m);  void ram(int gb);  void gpu(String m);
}
class RealPcBuilder implements PcBuilder {
  private String cpu, gpu; private int ram;
  public void cpu(String m) { cpu = m; }
  public void ram(int gb)   { ram = gb; }
  public void gpu(String m) { gpu = m; }
  Pc build() {                           // lấy sản phẩm
    if (cpu == null || ram == 0) throw new IllegalStateException();
    return new Pc(cpu, ram, gpu);
  }
}
class QuoteBuilder implements PcBuilder {
  private String text = "";
  public void cpu(String m) { text += "CPU " + m + "\\n"; }
  public void ram(int gb)   { text += "RAM " + gb + " GB\\n"; }
  public void gpu(String m) { text += "Card " + m + "\\n"; }
  String result() { return text; }
}
class Assembler {                        // Director
  void gamingPc(PcBuilder b) { b.cpu("i7"); b.ram(32); b.gpu("RTX"); }
}`,
    afterNote: 'Vẫn một `gamingPc()`. Đưa `RealPcBuilder` vào thì ra máy. Đưa `QuoteBuilder` vào thì ra bảng báo giá. Ví dụ rút gọn còn ba linh kiện.',
    uml: {
      nodes: [
        { id: 'dir', kind: 'class', role: 'Director', name: 'Assembler', members: ['+ gamingPc(b)'], x: 0, y: 0, tip: 'Giữ thứ tự các bước. Nó chỉ biết `PcBuilder`, không biết kết quả là máy hay bảng báo giá. Vai trò này không bắt buộc: Client có thể tự gọi từng bước.' },
        { id: 'b', kind: 'interface', role: 'Builder', name: 'PcBuilder', members: ['+ cpu(m)', '+ ram(gb)', '+ gpu(m)'], x: 2, y: 0, tip: 'Danh sách các bước dựng. Ở đây không có hàm lấy kết quả, vì máy tính và bảng báo giá là hai kiểu khác nhau. Sách Head First (tr. 615) đặt hàm đó ngay trong AbstractBuilder. Lý do: mọi builder ở đó cùng trả về một kiểu.' },
        { id: 'real', kind: 'class', role: 'ConcreteBuilder', name: 'RealPcBuilder', members: ['+ cpu(m)', '+ ram(gb)', '+ gpu(m)', '+ build(): Pc'], x: 1, y: 1, tip: 'Ghi nhớ từng linh kiện. Đến `build()` mới tạo máy và trao ra. Đây cũng là chỗ để kiểm tra thiếu đủ.' },
        { id: 'quote', kind: 'class', role: 'ConcreteBuilder', name: 'QuoteBuilder', members: ['+ cpu(m)', '+ ram(gb)', '+ gpu(m)', '+ result(): String'], x: 3, y: 1, tip: 'Nhận đúng các bước đó nhưng ghi thành chữ. Cùng một quy trình, kết quả ở dạng khác. Sách GoF (sách gốc về pattern) gọi mỗi dạng là một biểu diễn (representation).' },
        { id: 'pc', kind: 'class', role: 'Product', name: 'Pc', members: ['cpu, ram, gpu'], x: 1, y: 2, tip: 'Product là sản phẩm: món đồ nhiều phần cần làm ra.' },
      ],
      edges: [
        { from: 'dir', to: 'b', kind: 'depend', label: 'gọi các bước', tip: 'Ở đây Director nhận builder qua tham số. Sách GoF (sách gốc về pattern) thường vẽ Director giữ luôn một Builder. Ý nghĩa như nhau.' },
        { from: 'real', to: 'b', kind: 'realize', label: '', tip: 'RealPcBuilder có đủ các bước mà interface yêu cầu. Nhờ vậy Director dùng được nó mà không cần biết tên class.' },
        { from: 'quote', to: 'b', kind: 'realize', label: '', tip: 'QuoteBuilder cũng có đủ các bước đó. Thêm một dạng kết quả mới mà Director không phải sửa.' },
        { from: 'real', to: 'pc', kind: 'depend', label: 'tạo', tip: 'Chỉ builder này biết cách tạo ra Pc.' },
      ],
    },
    seq: {
      title: 'Lắp một máy chơi game',
      actors: [{ id: 'cl', name: 'Client' }, { id: 'd', name: 'Assembler' }, { id: 'b', name: 'RealPcBuilder' }, { id: 'p', name: 'Pc' }],
      steps: [
        { from: 'cl', to: 'b', msg: 'new RealPcBuilder()', text: 'Client là đoạn code cần chiếc máy. Nó chọn builder, tức là chọn dạng kết quả muốn nhận.' },
        { from: 'cl', to: 'd', msg: 'gamingPc(builder)', text: 'Client đưa builder cho Director. Từ đây Director lo thứ tự các bước.' },
        { from: 'd', to: 'b', msg: 'cpu("i7")', text: 'Bước đầu tiên. Builder chỉ ghi nhớ, chưa tạo máy.' },
        { from: 'd', to: 'b', msg: 'ram(32), gpu("RTX")', text: 'Hai bước tiếp theo. Nếu là máy văn phòng thì bỏ qua bước gắn card.' },
        { from: 'cl', to: 'b', msg: 'build()', text: 'Đã xong các bước. Client lấy máy từ builder, không phải từ Director.' },
        { from: 'b', to: 'p', msg: 'new Pc(cpu, ram, gpu)', text: 'Giờ máy mới được tạo. Bản code đầy đủ còn kiểm tra trước: thiếu CPU thì báo lỗi, không giao máy dở dang.' },
        { from: 'b', to: 'cl', msg: 'Pc hoàn chỉnh', ret: true, text: 'Client nhận máy hoàn chỉnh. Nó không cần biết bên trong được lắp thế nào.' },
      ],
    },
    principles: [
      ['Đóng gói việc tạo', 'Nơi dùng không thấy cách lắp bên trong sản phẩm.'],
      ['Single Responsibility', 'Director giữ trình tự, builder lo lắp ráp, sản phẩm chỉ lo việc của nó.'],
      ['Program to an interface', 'Director chỉ biết `PcBuilder`.'],
      ['Open/Closed', 'Thêm biểu diễn mới bằng một builder mới, không sửa Director.'],
    ],
    pros: ['Tạo object qua từng bước. Bước nào không cần thì bỏ, cần khác thì đổi.', 'Có một chỗ rõ ràng để kiểm tra thiếu đủ trước khi giao sản phẩm.', 'Một quy trình cho ra nhiều dạng kết quả, như máy và bảng báo giá.'],
    cons: ['Nhiều class hơn. Builder thường phải ghi lại các thuộc tính của sản phẩm.', 'Người gọi phải biết cần bước nào, thứ tự ra sao. Dùng factory (xem bên dưới) thì không phải biết nhiều như vậy.', 'Quên một bước bắt buộc thì trình biên dịch không báo. Đến lúc `build()` kiểm tra mới lộ.'],
    avoid: 'Object chỉ có hai, ba thuộc tính và cái nào cũng bắt buộc. Khi đó constructor thường là đủ.',
    recall: [
      ['Gọi hàm tạo một lần với cả dãy giá trị thì dễ nhầm ở đâu? Builder chữa chỗ đó ra sao?', 'Các giá trị chỉ phân biệt nhau bằng thứ tự, viết ngược hai giá trị cùng kiểu là sai mà không ai báo. Với Builder, mỗi phần là một bước có tên riêng, nên khó nhầm.'],
      ['Ở cửa hàng máy tính, ai biết thứ tự, ai biết cách làm, và khi nào mới nhận được máy?', 'Người đọc công thức (Director) biết thứ tự. Người thợ (builder) biết cách làm. Nghe đủ các món, thợ mới ráp và giao máy.'],
    ],
    feynman: {
      q: 'Giải thích Builder cho một bạn chưa học lập trình, bằng ví dụ của riêng bạn (không dùng máy tính hay xây nhà). Nói rõ: thứ gì cần nhiều bước, ai làm từng bước, khi nào mới nhận được thành phẩm.',
      points: [
        { id: 'steps', label: 'Thứ cần tạo có nhiều phần hoặc nhiều bước', w: 4, any: ['từng bước', 'nhiều bước', 'các bước', 'nhiều phần', 'nhiều thành phần', 'lần lượt', 'từng phần', 'từng món', 'đầu tiên + sau đó', 'trước + rồi', 'từng lớp', 'từng công đoạn'], hint: 'Kể ít nhất hai bước để làm ra thứ đó.' },
        { id: 'who', label: 'Có người chuyên làm, người yêu cầu không cần biết cách làm', w: 3, any: ['không cần biết', 'không phải biết', 'không cần tự', 'không phải tự', 'thợ', 'đầu bếp', 'nhân viên', 'người làm', 'giao cho', 'nhờ', 'đội thợ', 'yêu cầu'], hint: 'Ai làm, và người đặt có phải biết cách làm không?' },
        { id: 'end', label: 'Xong hết mới nhận thành phẩm', w: 3, any: ['hoàn chỉnh', 'thành phẩm', 'cuối cùng', 'xong mới', 'khi xong', 'hoàn thành', 'làm xong', 'xong hết', 'xong xuôi', 'giao lại', 'nhận được'], hint: 'Thành phẩm được trao vào lúc nào?' },
      ],
      model: 'Đặt một bó hoa: tôi yêu cầu lần lượt chọn hoa chính, thêm lá, gói giấy, buộc nơ. Người thợ cắm hoa làm từng bước, tôi không cần biết cách cắm. Cùng các yêu cầu đó, tiệm khác có thể làm thành giỏ hoa. Cuối cùng, khi xong hết, tôi mới nhận bó hoa hoàn chỉnh.',
    },
    cite: [
      { hf: 614, key: 'constructed in steps', note: 'mục đích của Builder' },
      { hf: 615, key: 'multistep and varying process', note: 'so với factory một bước' },
      { hf: 615, key: 'internal representation of the product', note: 'che giấu bên trong sản phẩm' },
      { hf: 615, key: 'more domain knowledge', note: 'nhược điểm: client phải hiểu nhiều hơn' },
      { hf: 134, key: 'interface for creating an object', note: 'định nghĩa Factory Method để so sánh' },
      { hf: 289, key: 'skeleton of an algorithm', note: 'định nghĩa Template Method để so sánh' },
    ],
  },

  stage2: {
    image: { file: 'campus-map.webp', alt: 'Toàn cảnh khuôn viên UIT trong game nhìn từ trên xuống', cap: 'Bản đồ người chơi thấy. Phần gốc do công cụ dựng. Sau đó nhóm phủ thêm nền mới, nhà hoàn chỉnh, hàng rào và phần lớn cây lên trên. Nhà nháp thì ẩn đi.' },
    feature: 'Khuôn viên có hơn ba vạn ô nền, cùng hàng rào, đèn, cây, tòa nhà và tường giới hạn. Dữ liệu bố cục nằm trong file. Lập trình viên chạy một lệnh, công cụ đọc dữ liệu và dựng lại scene `CampusPixelArt.tscn`. Người chơi không bao giờ chạy công cụ này.',
    why: 'Một scene phức tạp, nhiều loại phần, nhiều bước, phải dựng lại mỗi khi dữ liệu đổi. Đó đúng là bài toán của Builder. Bản demo cổng A và bản toàn khuôn viên có chung phần nền, nên `CampusPixelBuilder` kế thừa `GateDemoBuilder` rồi thêm bước riêng.',
    roles: [
      { role: 'ConcreteBuilder (lớp cha)', cls: 'GateDemoBuilder', file: C + 'gate_demo_builder.gd', duty: 'Dựng phần chung: nền, hàng rào, đèn, cổng A, tường giới hạn. Cũng được dùng một mình để dựng bản demo cổng, tức bản đồ nhỏ quanh cổng A.' },
      { role: 'ConcreteBuilder', cls: 'CampusPixelBuilder', file: C + 'campus_pixel_builder.gd', duty: 'Gọi `super.build()` để class cha dựng phần chung. Sau đó thêm tòa nhà nháp, cây và chỉnh vật nào ẩn, vật nào hiện.' },
      { role: 'Builder phụ', cls: 'CampusSceneBuilder', file: C + 'campus_scene_builder.gd', duty: 'Dựng nhánh `Phase02` qua `apply()`. Nhánh này chứa vật giữ chỗ (placeholder), tức hình khối tạm, kèm va chạm.' },
      { role: 'Client, gần với Director', cls: 'campus_pixel_cli.gd', file: C + 'campus_pixel_cli.gd', duty: 'Script chạy bằng dòng lệnh. Nó nạp dữ liệu, tạo builder, gọi `build()`, so sánh rồi lưu. Nó không gọi từng bước nên chưa phải Director thật.' },
      { role: 'Product', cls: 'CampusPixelArt', file: PRODUCT, duty: 'Bản đồ khuôn viên. Nó gồm nhiều node xếp thành cây, lưu trong một file scene.' },
    ],
    uml: {
      nodes: [
        { id: 'gcli', kind: 'class', role: 'Client', name: 'gate_demo_cli.gd', file: C + 'gate_demo_cli.gd', members: ['- _run()'], x: 0, y: 0, tip: 'Dùng thẳng class cha để dựng GatePixelArtDemo.tscn. Vậy GateDemoBuilder tự nó cũng là một builder dùng được.' },
        { id: 'cli', kind: 'class', role: 'Client / gần Director', name: 'campus_pixel_cli.gd', file: C + 'campus_pixel_cli.gd', members: ['- _run()'], x: 0, y: 1, tip: 'Gọi build() đúng một lần. Thứ tự các bước không nằm ở đây, nên nó chỉ gần giống Director. Riêng tài liệu DESIGN_RATIONALE của dự án thì gọi các file CLI là director.' },
        { id: 'gate', kind: 'class', role: 'ConcreteBuilder', name: 'GateDemoBuilder', file: C + 'gate_demo_builder.gd', members: ['+ build(root)', '- _paint_ground()', '- _fences()', '- _data_props()', '- _bounds()'], x: 1, y: 0, tip: 'build() gọi các bước theo thứ tự cố định. Tên bước có dấu `_` ở đầu. Theo quy ước GDScript, đó là phương thức nội bộ, bên ngoài không gọi.' },
        { id: 'pix', kind: 'class', role: 'ConcreteBuilder', name: 'CampusPixelBuilder', file: C + 'campus_pixel_builder.gd', members: ['+ build(root)', '- _buildings()', '- _trees()', '- _placeholder_visibility()'], x: 1, y: 1, tip: 'Viết lại build(): gọi super.build() trước, rồi thêm ba bước. Nó không viết lại bước nào của class cha.' },
        { id: 'sub', kind: 'class', role: 'Builder phụ', name: 'CampusSceneBuilder', file: C + 'campus_scene_builder.gd', members: ['+ plan(root)', '+ apply(root)', '+ record_filter'], x: 2, y: 0, tip: 'GateDemoBuilder tạo ra nó, rồi gọi apply() để dựng phần Phase02.' },
        { id: 'prod', kind: 'data', role: 'Product', name: 'CampusPixelArt.tscn', file: PRODUCT, members: ['Phase02', 'Ground', 'World'], x: 2, y: 1, tip: 'Bản đồ khuôn viên. build() nhận nó qua tham số root và sửa thẳng lên đó, không tạo bản mới.' },
      ],
      edges: [
        { from: 'gcli', to: 'gate', kind: 'depend', label: 'build(scene)', tip: 'Tạo một GateDemoBuilder rồi gọi build().' },
        { from: 'cli', to: 'pix', kind: 'depend', label: 'build(scene)', tip: 'Tạo thẳng CampusPixelBuilder. Không có kiểu Builder chung nào ở giữa.' },
        { from: 'pix', to: 'gate', kind: 'inherit', label: '', tip: 'extends GateDemoBuilder. Class con dùng lại các bước nhờ kế thừa. Nó không giữ một builder khác bên trong.' },
        { from: 'gate', to: 'sub', kind: 'depend', label: 'apply()', tip: 'Tạo CampusSceneBuilder ngay trong build().' },
        { from: 'pix', to: 'prod', kind: 'depend', label: 'thêm node', tip: 'Thêm World/BuildingArt và World/Trees.' },
        { from: 'sub', to: 'prod', kind: 'depend', label: 'dựng Phase02', tip: 'Thêm và cập nhật node trong nhánh Phase02 của scene.' },
      ],
    },
    seq: {
      title: 'Dựng lại khuôn viên từ dòng lệnh',
      actors: [{ id: 'c', name: 'campus_pixel_cli' }, { id: 'p', name: 'CampusPixelBuilder' }, { id: 'g', name: 'GateDemoBuilder' }, { id: 's', name: 'CampusSceneBuilder' }],
      steps: [
        { from: 'c', to: 'p', msg: 'new(result, config)', text: 'CLI là script chạy bằng dòng lệnh. Nó mở bản đồ có sẵn và tạo builder. Nó cũng ghi lại nội dung bản đồ lúc này để lát nữa so sánh.', code: { s: 'cliBuild', a: 21, b: 24 } },
        { from: 'c', to: 'p', msg: 'build(scene)', text: 'Chỉ một lời gọi. CLI không biết bên trong có bao nhiêu bước.', code: { s: 'cliBuild', a: 26, b: 26 } },
        { from: 'p', to: 'g', msg: 'super.build(root)', text: 'Chạy phần chung ở class cha trước. Hai cột này là hai class, nhưng thật ra chỉ có một object.', code: { s: 'pixelBuild', a: 43, b: 44 } },
        { from: 'g', to: 's', msg: 'apply(phase02)', text: 'Nhờ builder phụ dựng các vật giữ chỗ (hình khối tạm) kèm va chạm.', code: { s: 'gateBuild', a: 102, b: 106 } },
        { from: 'g', to: 'g', msg: '_paint_ground() → _fences() → …', text: 'Ba dòng này dựng nền, hàng rào, đèn. Cổng A và tường giới hạn nằm ở các dòng sau, ngoài đoạn trích. Thứ tự viết sẵn trong hàm, bên ngoài không đổi được.', code: { s: 'gateBuild', a: 115, b: 117 } },
        { from: 'g', to: 'p', msg: 'report', ret: true, text: '`report` là biên bản gồm lỗi và số liệu, không phải sản phẩm. Có lỗi thì class con dừng tại đây và trả biên bản về. CLI thấy lỗi thì in ra rồi thoát, không lưu file.', code: { s: 'pixelBuild', a: 45, b: 46 } },
        { from: 'p', to: 'p', msg: '_buildings() → _trees() → …', text: 'Ba bước riêng của bản đồ cả trường: tòa nhà nháp, cây, chỉnh ẩn hiện.', code: { s: 'pixelBuild', a: 47, b: 50 } },
        { from: 'c', to: 'c', msg: 'so snapshot, lưu nếu khác', text: 'Bản đồ không đổi thì không ghi file. Có đổi thì sao lưu file cũ rồi lưu bản mới. Nếu chạy kèm `--check` thì chỉ báo lỗi, không ghi.', code: { s: 'cliSave', a: 36, b: 50 } },
      ],
    },
    walk: [
      { s: 'pixelBuild', text: 'Chín dòng này là cách dựng bản đồ cả trường. Class cha dựng phần chung, class con thêm ba bước.', notes: [
        { line: 44, has: 'super.build(root)', t: 'Class con gọi class cha để dựng phần chung. Template Method thì ngược lại: class cha gọi xuống class con.' },
        { line: 45, has: 'report.errors', t: 'Phần chung có lỗi thì dừng, không dựng tiếp lên trên.' },
      ] },
      { s: 'pixelInit', text: '`area` là vùng đất cần dựng. Các bước dựng nền, hàng rào, đèn và tường giới hạn đều đọc biến này. Ở class cha, `area` là ô vuông quanh cổng. Class con đổi nó thành cả khuôn viên, thế là dùng lại được các bước cũ.', notes: [{ line: 21, has: 'campus_area()', t: 'Tính lại vùng cần dựng. Hai class khác nhau ở dữ liệu này, không phải ở việc viết lại các bước vẽ nền.' }] },
      { s: 'ensure', text: 'Hai hàm phụ giúp chạy lại nhiều lần vẫn ra một kết quả. `_ensure()` tìm node cũ, không có mới tạo. `_clear()` xóa các node con cũ trước khi dựng lại.', notes: [{ line: 143, has: 'node == null', t: 'Có node cũ thì dùng lại. Builder này sửa bản đồ có sẵn, không dựng từ số không.' }] },
    ],
    benefits: [
      'Cùng dữ liệu thì phần do công cụ sinh ra giống hệt nhau; riêng cụm cổng A được giữ nguyên nếu đã chỉnh tay. Bộ kiểm tra tự động chạy `--check` để phát hiện scene cũ hơn dữ liệu.',
      'Bản demo cổng và bản toàn khuôn viên dùng chung phần nền, hàng rào, đèn, giới hạn.',
      'Mỗi bước là một hàm nhỏ, hỏng ở đâu tìm ở đó.',
    ],
    without: 'Phải đặt tay hơn ba vạn ô nền trong editor, và làm lại mỗi khi bố cục đổi. Hoặc viết hai script dựng riêng cho demo cổng và cho khuôn viên, chép phần vẽ nền và hàng rào sang nhau. Sửa một bên, quên bên kia, hai bản đồ lệch nhau mà không ai biết.',
    withoutCode: `# Phác họa, KHÔNG có trong game
func make_campus():        # script 1
	paint_ground(); fences(); lamps(); bounds()
	buildings(); trees()
	save("campus.tscn")

func make_gate_demo():     # script 2: chép lại từ script 1
	paint_ground(); fences(); lamps(); bounds()
	save("gate.tscn")`,
    limits: [
      'Không có Builder trừu tượng và không có Director độc lập: thứ tự bước cố định trong `build()`, bên ngoài không đổi được.',
      'Lớp con gắn chặt với lớp cha: nó dùng thẳng đường dẫn node do lớp cha tạo, như `DemoOverlay/MissingFenceArt`.',
      '`snapshot()` liệt kê cứng các đường dẫn. Thêm bước mới mà quên thêm vào đây, CLI sẽ báo “no changes” và không lưu.',
    ],
    drift: [
      { t: 'Hai builder và CLI của báo cáo không đổi dòng nào từ commit đó tới nay; đoạn trích dòng 21–26 vẫn khớp. Khi soạn bài này, chạy lại `--check` trên code hiện tại vẫn ra đúng số của báo cáo: 34.488 ô nền, 7 tòa nhà, 58 cây, 16 đèn.', s: 'cliBuild' },
      { t: 'Chú thích Hình 7.30 chưa đúng, ngay cả ở commit của báo cáo. Ảnh là `main.tscn`, scene này phủ hoặc ẩn phần lớn sản phẩm của `CampusPixelBuilder`: nền ô bị `CampusGroundV02` che, hàng rào bị ẩn, 7 tòa nhà nháp bị ẩn, 45 trong 58 cây bị ẩn. Phần còn dùng trực tiếp là va chạm, 16 đèn, cổng A và 13 cây.', s: 'hidden' },
      { t: 'Báo cáo bỏ sót `CampusGroundV02Builder`, đã có từ commit đó. `build()` của nó tạo gốc mới và trả về sản phẩm, gần Builder chuẩn hơn. Câu “`build()` nhận scene có sẵn” chỉ đúng với hai builder trong báo cáo.', s: 'groundBuild' },
      { t: 'Mới so với báo cáo: `export_presets.cfg` nay loại các file builder và CLI khuôn viên khỏi mọi bản xuất. Người chơi chỉ nhận scene đã dựng, không nhận công cụ.' },
    ],
    recall: [
      ['Trong game, Builder dựng cái gì, và ai chạy nó?', 'Dựng bản đồ trường từ dữ liệu. Lập trình viên chạy `campus_pixel_cli.gd` trước khi phát hành. Người chơi chỉ dùng bản đồ đã dựng sẵn.'],
      ['Vì sao phải nói trước đây chỉ là biến thể của Builder?', 'Vì thiếu hai vai. Không có Director riêng, builder tự giữ thứ tự các bước. Cũng không có kiểu Builder chung.'],
    ],
    cite: [{ rp: '7.2.7', note: 'Builder trong đồ án' }, { rp: '7.3.1', note: 'bảng mức độ: biến thể, không có Director độc lập' }, { s: 'pixelBuild' }, { s: 'gateBuild' }, { s: 'cliBuild' }, { s: 'cliSave' }, { s: 'gateCli' }, { s: 'buildings' }, { s: 'snapPaths' }],
  },

  quiz: [
    { id: 'bld-q1', stage: 1, level: 1, core: true, q: 'Tình huống nào hợp với Builder nhất?', options: [
      { t: 'Cần đổi công thức tính phí ngay khi chương trình đang chạy', why: 'Đó là thay thuật toán, thuộc Strategy.' },
      { t: 'Cần tạo một báo cáo gồm nhiều phần tùy chọn, dựng lần lượt từng phần', ok: true, why: 'Đúng: sản phẩm phức tạp, nhiều bước, nhiều phần tùy chọn.' },
      { t: 'Cần lưu lại trạng thái văn bản để người dùng bấm hoàn tác', why: 'Đó là Memento.' },
      { t: 'Cần tạo một đối tượng chỉ có tên và tuổi, cả hai đều bắt buộc', why: 'Constructor hai tham số là đủ, Builder ở đây là thừa.' } ] },
    { id: 'bld-q11', stage: 1, level: 1, core: true, q: 'Theo Builder, một chiếc máy tính nhiều linh kiện được tạo ra thế nào?', options: [
      { t: 'Nơi bán hàng gọi hàm tạo một lần, đưa đủ mọi giá trị theo thứ tự', why: 'Đó là cách cũ. Viết ngược hai giá trị cùng kiểu là sai mà không ai báo.' },
      { t: 'Class cha giữ thứ tự các bước, class con viết lại bước còn trống', why: 'Đó là Template Method.' },
      { t: 'Chép một chiếc máy có sẵn rồi sửa lại vài linh kiện cho khớp đơn', why: 'Chép từ bản có sẵn là ý khác. Builder lắp dần từ từng phần.' },
      { t: 'Một object riêng lắp từng bước, xong hết mới giao chiếc máy', ok: true, why: 'Đúng: có người chuyên lắp, có từng bước, và chỉ nhận máy khi đã đủ.' } ] },
    { id: 'bld-q3', stage: 1, level: 2, core: true, q: 'Builder khác Factory (một pattern khác cũng lo việc tạo object) ở điểm nào?', options: [
      { t: 'Builder lắp qua nhiều bước rồi mới giao; Factory gọi một lần là có ngay', ok: true, why: 'Đúng: Builder lo lắp thế nào, Factory lo tạo loại nào.' },
      { t: 'Builder dùng để sắp xếp các class; chỉ có Factory mới dùng để tạo object', why: 'Cả hai đều thuộc nhóm lo việc tạo object (Creational).' },
      { t: 'Builder bắt buộc phải có class cha và class con; Factory thì không cần', why: 'Builder chuẩn không cần kế thừa: các bước do một object riêng làm.' },
      { t: 'Builder chỉ ra được một loại kết quả; Factory tạo được nhiều loại', why: 'Cùng các bước, đổi builder là ra kết quả khác, như máy và bảng báo giá.' } ] },
    { id: 'bld-q5', stage: 2, level: 1, core: true, q: 'Trong game, `CampusPixelBuilder` dựng bản đồ trường vào lúc nào?', options: [
      { t: 'Mỗi lần người chơi vào khuôn viên, để vẽ bản đồ', why: 'Người chơi dùng bản đồ đã dựng sẵn, không chạy builder.' },
      { t: 'Khi server khởi động, để gửi bản đồ cho client', why: 'Server không dựng bản đồ; builder bị loại khỏi cả bản xuất cho server.' },
      { t: 'Khi lập trình viên chạy công cụ dòng lệnh, trước khi phát hành', ok: true, why: 'Đúng: `campus_pixel_cli.gd` gọi builder rồi lưu bản đồ thành file. Các bài test cũng chạy nó để kiểm tra.' },
      { t: 'Khi người chơi đổi trang phục hoặc mở khóa bản đồ', why: 'Hai việc đó không liên quan tới dựng bản đồ.' } ] },
    { id: 'bld-q12', stage: 2, level: 1, core: true, q: 'Vì sao việc dựng bản đồ trường hợp với Builder?', options: [
      { t: 'Vì bản đồ có rất nhiều phần, dựng qua nhiều bước và phải dựng lại khi dữ liệu đổi', ok: true, why: 'Đúng: một sản phẩm nhiều phần, nhiều bước. Giao cho builder thì chạy lại một lệnh là xong.' },
      { t: 'Vì khi người chơi di chuyển thì nhiều phần khác của game phải được báo ngay', why: 'Báo tin cho nhiều nơi là việc của Observer.' },
      { t: 'Vì có nhiều cách tính điểm, và phải đổi cách tính ngay lúc đang chơi', why: 'Đổi qua lại giữa nhiều cách làm là việc của Strategy.' },
      { t: 'Vì bản đồ chỉ gồm hai, ba phần, và sẽ không bao giờ phải dựng lại', why: 'Nếu vậy thì làm tay một lần là đủ, không cần Builder.' } ] },
    { id: 'bld-q6', stage: 2, level: 2, s: 'pixelBuild', q: '`super.build()` ghi một lỗi vào `report.errors`. Điều gì xảy ra tiếp theo?', options: [
      { t: 'Lớp con bỏ qua lỗi và vẫn thêm tòa nhà, cây', why: 'Câu `if` ngay sau đó trả về sớm, ba bước riêng không chạy.' },
      { t: 'Hàm trả `report` ngay; CLI in lỗi và thoát, không lưu file', ok: true, why: 'Đúng: dòng 45–46 dừng ở lớp con, còn CLI kiểm tra lại `report.errors` rồi `quit(1)`.' },
      { t: 'Builder tự xóa scene cũ rồi dựng lại từ đầu', why: 'Không có cơ chế thử lại nào trong đoạn code.' },
      { t: 'CLI vẫn lưu phần đã dựng được để xem lại', why: 'CLI thoát trước khi tới phần `pack` và `save`, nên file cũ còn nguyên.' } ] },
    { id: 'bld-q7', stage: 2, level: 2, s: 'gateBuild', q: 'Dựa vào đoạn code, thứ tự các bước dựng do ai quyết định?', options: [
      { t: 'Chính `GateDemoBuilder.build()`, viết cứng trong thân hàm', ok: true, why: 'Đúng: đây là lý do báo cáo xếp vào biến thể, không có Director độc lập.' },
      { t: '`campus_pixel_cli.gd`, vì nó là Director của pattern', why: 'CLI chỉ gọi `build()` một lần, không gọi từng bước.' },
      { t: '`CampusSceneBuilder`, vì nó được gọi đầu tiên', why: 'Nó chỉ dựng phần `Phase02` khi được yêu cầu.' },
      { t: 'File dữ liệu bố cục, vì mỗi bản ghi có số thứ tự', why: 'Dữ liệu nói có gì ở đâu, không nói bước nào chạy trước.' } ] },
    { id: 'bld-q8', stage: 2, level: 2, s: 'cliSave', q: 'Dữ liệu bố cục đã đổi nhưng scene chưa dựng lại. Chạy CLI với `--check` thì sao?', options: [
      { t: 'CLI dựng lại, sao lưu file cũ rồi ghi scene mới', why: 'Đó là khi không có `--check`.' },
      { t: 'CLI in “no changes” vì file scene chưa ai sửa', why: 'Phép so sánh dùng nội dung trước và sau khi dựng. Dữ liệu đổi nên hai bên khác nhau.' },
      { t: 'CLI hỏi lập trình viên có muốn ghi đè hay không', why: 'Script chạy không giao diện và không có câu hỏi nào.' },
      { t: 'CLI báo scene đã cũ, thoát với mã lỗi, không ghi gì', ok: true, why: 'Đúng: dòng 41–45. Nhờ vậy bộ kiểm tra tự động bắt được scene lỗi thời.' } ] },
    { id: 'bld-q9', stage: 2, level: 3, s: 'pixelBuild', q: 'Vì sao đoạn này KHÔNG phải Template Method?', options: [
      { t: 'Vì GDScript không cho phép ghi đè phương thức', why: 'GDScript cho ghi đè; chính `build()` ở đây đang ghi đè lớp cha.' },
      { t: 'Vì lớp cha có tới năm, sáu bước dựng, còn Template Method chỉ có một bước', why: 'Template Method là khung gồm nhiều bước; số bước không phải điểm phân biệt.' },
      { t: 'Vì lớp con gọi lên lớp cha, còn lớp cha không gọi bước nào do lớp con ghi đè', ok: true, why: 'Đúng: Template Method cần khung ở lớp cha gọi xuống bước của lớp con. Ở đây chiều gọi ngược lại.' },
      { t: 'Vì kết quả được lưu vào file thay vì giữ trong bộ nhớ', why: 'Nơi lưu kết quả không quyết định đó là pattern nào.' } ] },
    { id: 'bld-q10', stage: 2, level: 3, s: 'groundBuild', q: '`CampusGroundV02Builder.build()` khác `CampusPixelBuilder.build()` ở điểm nào?', options: [
      { t: 'Nó có Director riêng điều khiển từng lớp nền', why: 'Trình tự vẫn nằm trong `build()` của chính nó.' },
      { t: 'Nó tạo gốc mới và trả về sản phẩm, thay vì sửa scene được truyền vào', ok: true, why: 'Đúng: giống hàm lấy kết quả trong Builder chuẩn. `CampusPixelBuilder.build()` trả về `report`.' },
      { t: 'Nó chạy trong lúc chơi, còn `CampusPixelBuilder` thì không', why: 'Cả hai đều là công cụ lúc phát triển, có CLI riêng.' },
      { t: 'Nó kế thừa `CampusPixelBuilder` để thêm bước vẽ đường', why: 'Nó `extends RefCounted`; chỉ mượn `CampusPixelBuilder` để lấy vùng `area`.' } ] },
  ],

  cards: [
    { id: 'bld-c1', stage: 1, f: 'Builder giải quyết bài toán gì?', b: 'Object có nhiều phần, gọi hàm tạo một lần thì dài và dễ nhầm. Giao việc lắp cho một object riêng. Nó làm từng bước, xong hết mới trao.' },
    { id: 'bld-c2', stage: 1, f: 'Ở cửa hàng máy tính, ai là Director, ai là builder, đâu là Product?', b: 'Director là người đọc công thức, giữ thứ tự. Builder là người thợ, biết cách lắp. Product là chiếc máy nhận được ở cuối.' },
    { id: 'bld-c3', stage: 1, f: 'Factory cũng là pattern chuyên tạo object. Phân biệt nhanh với Builder thế nào?', b: 'Gọi một lần là có hàng ngay → Factory. Qua nhiều bước rồi mới lấy → Builder.' },
    { id: 'bld-c9', stage: 1, f: 'Vì sao dùng Builder mà không dùng một hàm tạo thật dài?', b: 'Mỗi bước có tên nên khó nhầm, phần không cần thì bỏ. Nơi cần món đồ không phải biết cách lắp.' },
    { id: 'bld-c5', stage: 2, f: 'Builder nằm ở đâu trong game?', b: 'Ở công cụ dựng bản đồ trường. `GateDemoBuilder` và class con `CampusPixelBuilder` dựng. `campus_pixel_cli.gd` ra lệnh. Bản đồ lưu thành `CampusPixelArt.tscn`.' },
    { id: 'bld-c6', stage: 2, f: 'Vì sao Builder trong game chỉ là biến thể?', b: 'Không có Director riêng: builder tự giữ thứ tự các bước. Cũng không có kiểu Builder chung.' },
    { id: 'bld-c7', stage: 2, f: 'Class con dựng bản đồ gọi class cha làm phần chung rồi làm thêm. Sao không phải Template Method?', b: 'Vì chiều gọi ngược lại. Template Method là class cha gọi xuống bước do class con viết. Ở đây class con gọi class cha.' },
    { id: 'bld-c8', stage: 2, f: 'Các tòa nhà hoàn chỉnh trên bản đồ có do Builder tạo không?', b: 'Không. Builder chỉ tạo nhà nháp, nay đã bị ẩn. Nhà hoàn chỉnh do nhóm thêm tay sau đó, ở một file khác là `main.tscn`.' },
  ],

  viva: [
    { id: 'bld-v1', level: 'co-ban', kind: 'la-gi', q: 'Em hãy trình bày bản chất của Builder pattern: nó giải quyết vấn đề gì và bằng cách nào?',
      points: [
        { id: 'prob', label: 'Vấn đề: đối tượng phức tạp, nhiều phần, nhiều tham số', w: 3, any: ['đối tượng phức tạp', 'sản phẩm phức tạp', 'object phức tạp', 'complex object', 'nhiều tham số', 'nhiều thành phần', 'nhiều phần', 'nhiều thuộc tính', 'nhiều bộ phận', 'constructor + dài', 'telescoping', 'tham số tùy chọn', 'constructor + tham số', 'chục tham số', 'quá nhiều tham số', 'rắc rối', 'cồng kềnh', 'nhiều thứ', 'phức tạp + phần', 'nhiều lựa chọn', 'tùy chọn', 'tham số dài', 'quá nhiều thứ', 'một dòng new', 'constructor + khổ', 'constructor + khó', 'phức tạp + tạo', 'phức tạp + lắp', 'có hoặc không', 'nhiều chi tiết', 'nhiều cấu hình', 'nhiều món', 'nhiều linh kiện', 'nhiều giá trị', 'dễ nhầm', 'viết ngược', 'hàm tạo + dài'], hint: 'Loại object nào mà gọi hàm tạo một lần thì khó đọc, dễ nhầm?' },
        { id: 'sep', label: 'Tách việc xây dựng khỏi sản phẩm và nơi sử dụng', w: 4, any: ['tách + dựng', 'tách + tạo', 'tách + biểu diễn', 'tách + lắp', 'đóng gói + tạo', 'đóng gói + dựng', 'đối tượng riêng', 'class riêng', 'lớp riêng', 'đối tượng builder', 'giao cho builder', 'separate', 'che giấu', 'không cần biết bên trong', 'không cần biết cách', 'class builder', 'lớp builder', 'builder lo', 'builder riêng', 'sang builder', 'cho builder', 'không phải biết', 'không cần biết', 'tách riêng', 'class chuyên', 'chuyên trách', 'giao việc', 'giao cho một class', 'giao cho một đối tượng', 'nơi sử dụng + ráp', 'nơi dùng + ráp', 'không phải tự ráp', 'người dùng không biết', 'client không biết', 'client không cần', 'che đi', 'giấu đi', 'object riêng', 'object khác', 'đối tượng khác', 'class khác', 'người thợ', 'thợ lắp', 'thợ ráp', 'giao cho thợ', 'kêu thợ', 'nhờ thợ', 'khỏi cần biết', 'người khác lắp', 'người khác làm'], hint: 'Việc lắp ráp được giao cho ai?' },
        { id: 'step', label: 'Lắp từng bước, xong hết mới trao', w: 3, any: ['từng bước', 'nhiều bước', 'các bước', 'step by step', 'nhiều biểu diễn', 'lần lượt', 'bước cuối', 'từng hàm', 'từng phần', 'mỗi hàm + phần', 'mấy bước', 'dần dần', 'từ từ', 'cùng trình tự', 'cùng quy trình', 'từng công đoạn', 'từng bộ phận', 'từng khâu', 'từng chút', 'gọi lần lượt', 'dựng dần', 'ráp dần', 'tới đâu', 'từng cái', 'nhiều hàm', 'nhiều công đoạn', 'theo thứ tự', 'từng món', 'xong hết', 'xong mới', 'đủ mới giao', 'đủ rồi mới'], hint: 'Sản phẩm xuất hiện sau một lời gọi hay sau cả một quá trình?' },
      ],
      wrong: [{ any: ['builder trả về ngay', 'builder trả sản phẩm ngay', 'builder tạo trong một bước', 'builder tạo ngay trong một', 'builder gọi một lần là có', 'builder là gọi một lần'], fix: 'Trả sản phẩm ngay trong một lời gọi là đặc điểm của **factory**. Builder đi qua nhiều bước rồi mới trao sản phẩm.' },
        { any: ['builder chọn thuật toán', 'builder thay thuật toán'], fix: 'Thay cách làm là việc của **Strategy**. Builder lo tạo ra một món đồ qua nhiều bước.' },
        { any: ['builder là class cha', 'builder là lớp cha', 'builder thì class cha', 'builder thì lớp cha'], fix: 'Class cha giữ thứ tự, class con viết bước còn trống là **Template Method**. Builder giao việc lắp cho một object riêng.' }],
      model: 'Builder dùng khi cần tạo một object phức tạp, có nhiều phần. Nếu gọi hàm tạo một lần thì phải đưa cả dãy giá trị, rất dễ nhầm. Pattern giao việc tạo cho một object riêng gọi là builder. Builder có mỗi bước là một phương thức có tên rõ ràng, làm xong hết mới trao sản phẩm. Nơi cần dùng không phải biết bên trong lắp ra sao. Thứ tự các bước có thể để cho một class khác giữ, gọi là Director. Vẫn các bước đó, đổi builder thì ra dạng kết quả khác.',
      memo: 'Dựng từng bước, xong mới trao; Director gọi, builder lắp.',
      follow: [
        { miss: 'step', q: 'Nếu tôi viết một hàm `createHouse()` trả về ngôi nhà ngay, đó đã là Builder chưa?', points: [
          { id: 'no', label: 'Chưa, đó gần với factory hơn', w: 5, any: ['factory', 'không là builder', 'dạ chưa', 'chưa ạ', 'là chưa', 'chưa phải', 'chưa đâu', 'chưa vì', 'chưa đúng', 'chưa hẳn', 'không phải builder', 'không phải là builder', 'không phải ạ', 'không gọi là builder', 'không được gọi', 'không hẳn', 'không ạ', 'dạ không', 'em nghĩ chưa', 'theo em chưa'], hint: 'Trả ngay sản phẩm là cách của nhóm pattern nào?' },
          { id: 'why', label: 'Vì thiếu các bước dựng tách riêng, điều khiển được', w: 5, any: ['từng bước', 'nhiều bước', 'các bước', 'một bước', 'một lời gọi', 'quá trình', 'nhiều hàm', 'từng hàm', 'dần dần', 'bước riêng', 'những bước', 'lần lượt', 'từng phần', 'gọi một lần', 'một phát', 'trả ngay', 'trả luôn', 'ra luôn', 'từng cái', 'công đoạn', 'trả về ngay', 'chia nhỏ', 'không can thiệp', 'một hàm'], hint: 'Builder có gì mà hàm này không có?' } ],
          model: 'Chưa. Một lời gọi trả ngay sản phẩm thì gần với factory. Builder phải chia việc dựng thành các bước riêng rồi mới trao sản phẩm ở cuối.' },
        { q: 'Director có bắt buộc không?', points: [
          { id: 'opt', label: 'Không bắt buộc, client có thể tự gọi các bước', w: 6, any: ['không bắt buộc', 'không nhất thiết', 'có thể bỏ', 'client tự gọi', 'client gọi', 'không cần director', 'tùy chọn', 'dạ không', 'không có director', 'tự gọi', 'không cần cũng', 'không có cũng được', 'phần thêm', 'gọi trực tiếp', 'có thể không', 'không có cũng', 'bỏ được', 'bỏ đi cũng', 'tự làm', 'không nhất định', 'không phải lúc nào', 'thêm vào thôi', 'vẫn là builder'], hint: 'Nơi cần món đồ có tự gọi từng bước được không?' },
          { id: 'use', label: 'Hữu ích khi muốn dùng lại một trình tự', w: 4, any: ['trình tự', 'tái sử dụng', 'thứ tự', 'lặp lại', 'nhiều chỗ', 'nhiều nơi', 'chép lại', 'công thức', 'xài lại', 'dùng lại một', 'dùng lại cùng', 'dùng lại quy trình', 'dùng lại cách', 'dùng lại ở', 'quy trình', 'khỏi lặp', 'viết lại nhiều lần', 'gọi đi gọi lại', 'cùng một cách', 'mẫu có sẵn', 'một kiểu dựng', 'gom lại', 'gom vào'], hint: 'Director giữ điều gì?' } ],
          model: 'Không bắt buộc. Nơi cần món đồ có thể tự gọi từng bước. Director hữu ích khi muốn dùng lại cùng một trình tự ở nhiều nơi.' },
      ] },
    { id: 'bld-v9', level: 'ung-dung', kind: 'vi-sao', q: 'Vì sao em dùng Builder cho việc dựng bản đồ trường? Nếu không dùng thì sao?',
      points: [
        { id: 'why', label: 'Bản đồ có rất nhiều phần, phải dựng qua nhiều bước', w: 3, any: ['nhiều phần', 'nhiều bước', 'từng bước', 'các bước', 'nhiều thứ', 'nhiều chi tiết', 'nhiều loại', 'nhiều ô', 'ba vạn', '30000', '30 nghìn', '34 nghìn', '3 vạn', 'hàng chục nghìn', 'mấy chục nghìn', 'chục ngàn', 'phức tạp', 'quá lớn', 'rất lớn', 'rất to', 'nền + cây', 'nền + hàng rào', 'nền + nhà', 'cây + nhà', 'không xuể', 'cả đống', 'to quá', 'quá to'], hint: 'Trong bản đồ có những gì, và nhiều cỡ nào?' },
        { id: 'bad', label: 'Không dùng: đặt tay rồi làm lại mỗi khi bố cục đổi, hoặc chép code giữa hai công cụ', w: 4, any: ['đặt tay', 'bằng tay', 'làm tay', 'kéo tay', 'thủ công', 'tự tay', 'xếp tay', 'vẽ tay', 'từng ô', 'làm lại', 'đặt lại', 'vẽ lại', 'sửa lại hết', 'chép lại', 'chép code', 'copy', 'viết hai lần', 'hai công cụ', 'hai script', 'lặp code', 'trùng code', 'sửa hai nơi', 'sửa hai chỗ', 'quên bên kia', 'lệch nhau', 'mất công', 'tốn công', 'mất thời gian', 'tốn thời gian', 'rất lâu'], hint: 'Thử nghĩ phải tự đặt từng ô nền, rồi bố cục đổi.' },
        { id: 'good', label: 'Dùng rồi: chạy lại một lệnh, hai bản đồ dùng chung phần dựng nền', w: 3, any: ['chạy lại', 'một lệnh', 'chạy lệnh', 'chạy công cụ', 'dựng lại', 'tự dựng', 'tự động', 'dùng chung', 'xài chung', 'dùng lại', 'tái sử dụng', 'phần chung', 'khỏi viết lại', 'không phải viết lại', 'bản đồ cổng', 'cổng a', 'hai bản đồ', 'mỗi bước một hàm', 'dễ tìm lỗi', 'dễ sửa'], hint: 'Dữ liệu đổi thì phải làm gì? Bản đồ nhỏ quanh cổng A dùng lại được gì?' },
      ],
      model: 'Bản đồ trường có rất nhiều phần: hơn ba vạn ô nền, hàng rào, đèn, nhà nháp, cây. Nếu không dùng Builder, nhóm em phải đặt tay từng ô, và làm lại mỗi khi bố cục đổi. Hoặc phải viết hai công cụ riêng cho hai bản đồ, sửa bên này dễ quên bên kia. Giao việc dựng cho builder thì dữ liệu đổi chỉ cần chạy lại một lệnh. Bản đồ nhỏ quanh cổng A và bản đồ cả trường còn dùng chung phần dựng nền, hàng rào, đèn.',
      memo: 'Nhiều phần thì đừng đặt tay: giao builder, chạy lại một lệnh.',
      follow: [
        { miss: 'bad', q: 'Vậy mở bản đồ ra rồi đặt từng thứ bằng tay thì có gì không ổn?', points: [
          { id: 'hand', label: 'Quá nhiều ô, và phải làm lại khi bố cục đổi', w: 10, any: ['quá nhiều', 'rất nhiều', 'nhiều ô', 'ba vạn', '3 vạn', 'không xuể', 'làm lại', 'đặt lại', 'rất lâu', 'lâu lắm', 'mất công', 'tốn công', 'mất thời gian', 'tốn thời gian', 'dễ sai', 'dễ sót', 'bố cục đổi', 'dữ liệu đổi', 'sửa lại'], hint: 'Có bao nhiêu ô nền, và bố cục có đổi không?' } ],
          model: 'Bản đồ có hơn ba vạn ô nền nên đặt tay rất lâu và dễ sót. Mỗi lần bố cục đổi lại phải làm lại.' },
        { q: 'Viết một đoạn code dài, làm hết từ đầu tới cuối, cũng dựng được bản đồ. Chia thành builder có từng bước thì lợi gì hơn?', points: [
          { id: 'reuse', label: 'Bản đồ cổng A và bản đồ cả trường dùng chung các bước', w: 6, any: ['dùng chung', 'xài chung', 'dùng lại', 'tái sử dụng', 'hai bản đồ', 'cả hai bản', 'cổng a', 'bản đồ cổng', 'demo cổng', 'khỏi chép', 'không phải chép', 'không phải viết lại', 'phần chung'], hint: 'Có mấy bản đồ cần dựng phần nền?' },
          { id: 'small', label: 'Mỗi bước là một phần nhỏ, sai đâu tìm ở đó, thêm bước dễ', w: 4, any: ['từng bước', 'mỗi bước', 'bước nhỏ', 'hàm nhỏ', 'phần nhỏ', 'dễ tìm', 'dễ sửa', 'dễ đọc', 'dễ thêm', 'thêm bước', 'thêm một bước', 'hỏng ở đâu', 'sai ở đâu', 'sai đâu', 'tìm lỗi', 'dễ hiểu', 'dễ bảo trì'], hint: 'Hàng rào dựng sai thì tìm lỗi ở đâu?' } ],
          model: 'Bản đồ nhỏ quanh cổng A và bản đồ cả trường dùng chung được các bước nền, hàng rào, đèn, không phải chép code. Mỗi bước lại là một hàm nhỏ, hỏng ở đâu thì tìm ở đó.' },
      ] },
    { id: 'bld-v10', level: 'co-ban', kind: 'khac', q: 'Builder khác Template Method ở chỗ nào? Cả hai đều làm theo từng bước.',
      points: [
        { id: 'bld', label: 'Builder: các bước do một object riêng làm', w: 3, any: ['object riêng', 'đối tượng riêng', 'object khác', 'đối tượng khác', 'class riêng', 'lớp riêng', 'class khác', 'lớp khác', 'một object', 'người khác làm', 'hai người', 'người thợ', 'thợ làm', 'thợ lắp', 'thợ ráp', 'thợ thì lắp', 'nhờ thợ', 'thằng khác', 'giao cho người khác', 'director', 'người đọc', 'giao cho builder', 'giao cho một', 'builder làm', 'builder lắp', 'builder lo', 'composition', 'không cần kế thừa', 'không dùng kế thừa', 'không kế thừa'], hint: 'Trong chuyện cửa hàng, người đọc công thức có tự ráp máy không?' },
        { id: 'tm', label: 'Template Method: class cha giữ thứ tự, gọi xuống bước của class con', w: 4, any: ['quy trình chung', 'class cha giữ', 'lớp cha giữ', 'cha giữ', 'class cha gọi', 'lớp cha gọi', 'cha gọi', 'gọi xuống', 'class con viết', 'lớp con viết', 'con viết', 'class con làm', 'lớp con làm', 'class con điền', 'lớp con điền', 'con điền', 'con ghi đè', 'con override', 'con thay', 'con cài', 'template method + kế thừa', 'template + kế thừa', 'khung ở class cha', 'khung ở lớp cha', 'khung ở cha', 'khung nằm ở', 'chừa chỗ', 'chỗ trống', 'nằm ở class con', 'nằm ở lớp con', 'ở class con', 'ở lớp con', 'tờ lịch', 'lịch in sẵn', 'lịch tập', 'điền phần'], hint: 'Nghĩ tới tờ lịch của phòng gym: ai giữ thứ tự, ai điền phần còn trống?' },
        { id: 'goal', label: 'Mục đích: Builder để tạo ra một sản phẩm', w: 3, any: ['sản phẩm', 'tạo object', 'tạo đối tượng', 'tạo một object', 'tạo một đối tượng', 'tạo ra một', 'tạo ra object', 'tạo ra đối tượng', 'món đồ', 'nhận được một', 'có một chiếc máy', 'ra chiếc máy', 'ra máy', 'ra cái máy', 'giao máy', 'nhận máy', 'nhận cái máy', 'ra một chiếc', 'creational', 'khởi tạo', 'dựng một', 'dựng ra', 'lắp ra', 'để tạo', 'việc tạo', 'mục đích'], hint: 'Làm xong hết các bước của Builder thì nhận được gì?' },
      ],
      swap: 'Bạn đang nói ngược. Với Builder, một object riêng làm từng bước để tạo ra món đồ. Với Template Method, class cha giữ thứ tự và gọi xuống bước của class con.',
      sides: [
        { name: ['builder'], says: ['object riêng', 'đối tượng riêng', 'object khác', 'đối tượng khác', 'người thợ', 'thợ lắp', 'thợ ráp', 'thợ làm', 'giao cho thợ', 'nhờ thợ', 'có thợ', 'món đồ', 'sản phẩm', 'chiếc máy', 'lắp máy', 'ráp máy', 'lắp ra', 'báo giá', 'người đọc công thức', 'director', 'tạo object', 'tạo đối tượng', 'tạo ra object', 'tạo ra một object', 'tạo ra đối tượng', 'tạo ra một đối tượng', 'việc tạo', 'creational', 'xong mới giao', 'xong hết mới', 'không cần kế thừa', 'không dùng kế thừa', 'không cần class cha', 'không cần lớp cha'] },
        { name: ['template method', 'template'], says: ['quy trình chung', 'class cha', 'lớp cha', 'class con', 'lớp con', 'cha gọi', 'cha giữ', 'gọi xuống', 'con viết', 'con điền', 'con ghi đè', 'kế thừa', 'giữ khung', 'cái khung', 'khung sẵn', 'chỗ trống', 'phòng gym', 'tờ lịch', 'lịch tập', 'lịch in sẵn', 'tập chính', 'lớp yoga', 'behavioral', 'cách làm một việc', 'không tạo ra', 'không ra sản phẩm', 'không lo việc tạo'] },
      ],
      model: 'Cả hai đều có một dãy bước theo thứ tự, nhưng khác ở người làm các bước và ở mục đích. Với Builder, một object riêng làm từng bước, làm xong thì trao ra một sản phẩm. Giống người đọc công thức gọi từng món, còn thợ thì lắp máy. Với Template Method, class cha giữ thứ tự và gọi xuống những bước do class con viết. Giống tờ lịch in sẵn của phòng gym, mỗi lớp chỉ điền phần tập chính. Builder lo việc tạo object, Template Method lo cách làm một việc.',
      memo: 'Builder: thợ riêng lắp ra món đồ. Template Method: cha giữ khung, con điền chỗ trống.',
      follow: [
        { miss: 'goal', q: 'Làm xong hết các bước thì Builder cho em cái gì?', points: [
          { id: 'prod', label: 'Một sản phẩm hoàn chỉnh', w: 10, any: ['sản phẩm', 'món đồ', 'object', 'đối tượng', 'chiếc máy', 'thành phẩm', 'bản đồ', 'bảng báo giá', 'hoàn chỉnh', 'product'], hint: 'Khách hàng nhận được gì ở cuối?' } ],
          model: 'Một sản phẩm hoàn chỉnh, ví dụ chiếc máy tính đã lắp xong. Trong game là bản đồ trường.' },
        { q: 'Factory cũng là pattern tạo object. Vậy Builder khác Factory ở đâu?', points: [
          { id: 'b', label: 'Builder: nhiều bước, xong mới lấy', w: 5, any: ['từng bước', 'nhiều bước', 'các bước', 'mấy bước', 'từng phần', 'dần dần', 'từ từ', 'lần lượt', 'lắp dần', 'ráp dần', 'lắp từng', 'lắp thế nào', 'cách lắp', 'xong mới', 'xong hết', 'quá trình', 'nhiều công đoạn'], hint: 'Builder tạo sản phẩm trong bao nhiêu lời gọi?' },
          { id: 'f', label: 'Factory: một lời gọi là có ngay, lo chọn loại nào', w: 5, any: ['một lời gọi', 'gọi một lần', 'một lần gọi', 'một lần', 'một phát', 'có ngay', 'trả ngay', 'trả về ngay', 'trả luôn', 'có luôn', 'có hàng ngay', 'loại nào', 'chọn loại', 'class nào', 'một bước', 'ngay lập tức'], hint: 'Gọi Factory xong thì phải chờ thêm bước nào không?' } ],
          model: 'Factory gọi một lần là có object ngay, nó lo chọn loại nào. Builder đi qua nhiều bước rồi mới trao, nó lo lắp thế nào.',
          wrong: [
            { any: ['builder gọi một lần', 'builder thì gọi một lần', 'builder là gọi một lần', 'builder một lần', 'builder có ngay', 'builder thì có ngay', 'builder trả ngay', 'builder trả về ngay'], fix: 'Ngược rồi. Builder đi qua **nhiều bước** rồi mới trao.' },
            { any: ['factory lắp từng bước', 'factory thì lắp từng bước', 'factory làm từng bước', 'factory thì làm từng bước', 'factory đi qua nhiều bước', 'factory thì nhiều bước', 'factory thì từng bước', 'factory thì đi qua nhiều bước', 'factory lắp dần', 'factory lo lắp'], fix: 'Ngược rồi. Factory **gọi một lần** là có ngay.' } ] },
      ] },
    { id: 'bld-v3', level: 'ung-dung', kind: 'o-dau', q: 'Đồ án của em áp dụng Builder ở đâu? Chỉ rõ builder, sản phẩm và ai ra lệnh dựng.',
      points: [
        { id: 'feat', label: 'Tính năng: dựng scene khuôn viên từ dữ liệu', w: 2, any: ['khuôn viên', 'bản đồ', 'campus', 'dựng scene', 'khuôn viên trường', 'map', 'scene campus'], hint: 'Phần nào của game có quá nhiều chi tiết để đặt tay?' },
        { id: 'cb', label: 'ConcreteBuilder: GateDemoBuilder, CampusPixelBuilder', w: 4, any: ['campuspixelbuilder', 'gatedemobuilder', 'campus pixel builder', 'gate demo builder'], hint: 'Hai class builder, một cha một con, tên gì?' },
        { id: 'cli', label: 'Người ra lệnh: campus_pixel_cli.gd', w: 2, any: ['campus_pixel_cli', 'cli', 'dòng lệnh', 'command line', 'script chạy tay', 'script', 'tool', 'công cụ dòng lệnh', 'terminal', 'file lệnh', 'chạy lệnh', 'chạy một lệnh', 'chạy file'], hint: 'Lập trình viên chạy file nào để ra lệnh dựng?' },
        { id: 'prod', label: 'Sản phẩm: bản đồ lưu thành CampusPixelArt.tscn', w: 2, any: ['campuspixelart', 'tscn', 'node2d', 'cây node', 'sản phẩm là scene', 'product là scene', 'file scene', 'cây các node', 'scene khuôn viên', 'scene bản đồ', 'file cảnh', 'ra scene', 'thành scene', 'thành một scene', 'lưu thành', 'lưu ra', 'lưu bản đồ'], hint: 'Kết quả được lưu thành file nào?' },
      ],
      wrong: [{ any: ['chạy khi người chơi vào', 'chạy mỗi khi người chơi', 'dựng khi người chơi vào', 'dựng mỗi khi người chơi', 'dựng lúc chơi', 'dựng khi vào game', 'người chơi vào thì game dựng', 'người chơi vào thì builder', 'khi người chơi vào game thì builder', 'mỗi lần người chơi vào game thì builder', 'mỗi lần người chơi vào thì builder', 'khi người chơi mở game thì builder'], fix: 'Builder chạy **lúc phát triển**, không chạy khi chơi. Người chơi chỉ nạp scene đã dựng sẵn.' }],
      model: 'Nhóm em dùng Builder để dựng bản đồ trường từ dữ liệu bố cục. Có hai class builder. Class cha GateDemoBuilder lo phần chung: nền, hàng rào, đèn. Class con CampusPixelBuilder dùng lại phần đó rồi thêm nhà nháp và cây. Người ra lệnh là file campus_pixel_cli.gd: nó gọi builder dựng, xong thì lưu lại. Sản phẩm là bản đồ, lưu thành file CampusPixelArt.tscn. Đây là biến thể vì không có Director riêng. Công cụ này chỉ lập trình viên chạy, người chơi dùng bản đồ đã dựng sẵn.',
      memo: 'File lệnh bảo dựng, builder cha lo phần chung, builder con thêm nhà và cây.',
      follow: [
        { miss: 'cb', q: 'Hai class builder dựng bản đồ tên gì? Chúng quan hệ với nhau thế nào?', points: [
          { id: 'name', label: 'GateDemoBuilder và CampusPixelBuilder', w: 6, any: ['campuspixelbuilder', 'gatedemobuilder', 'campus pixel builder', 'gate demo builder'], hint: 'Tên class nằm trong thư mục campus, kết thúc bằng Builder.' },
          { id: 'rel', label: 'Quan hệ kế thừa, dùng super.build()', w: 4, any: ['kế thừa', 'extends', 'super', 'là lớp cha', 'là class cha', 'là lớp con', 'là class con', 'là con của', 'là cha của', 'cha con', 'lớp cha + lớp con', 'class cha + class con', 'cha của', 'con của', 'lớp trên', 'thừa kế'], hint: 'Class toàn khuôn viên dùng lại phần cổng bằng cách nào?' } ],
          model: 'GateDemoBuilder và CampusPixelBuilder. CampusPixelBuilder kế thừa GateDemoBuilder và gọi super.build() để dùng lại phần nền.' },
        { q: 'File lệnh `campus_pixel_cli.gd` có đúng là Director không?', points: [
          { id: 'no', label: 'Chưa đúng nghĩa, chỉ gần Director', w: 5, any: ['không hẳn', 'chưa hẳn', 'chưa phải', 'không phải', 'chỉ gần', 'gần với', 'gần giống', 'chưa đúng', 'hơi giống', 'gần director', 'không đúng nghĩa', 'không đúng hẳn', 'không hoàn toàn', 'là chưa', 'dạ chưa', 'chưa ạ', 'không ạ', 'dạ không', 'không thật sự', 'chưa thật sự', 'chỉ giống', 'na ná', 'một phần'], hint: 'Báo cáo dùng chữ gì để tả vai trò này?' },
          { id: 'why', label: 'Vì chỉ gọi build() một lần, trình tự nằm trong builder', w: 5, any: ['một lần', 'trong build', 'bên trong build', 'không gọi từng bước', 'không điều khiển', 'trình tự', 'thứ tự', 'một phát', 'đúng một hàm', 'một hàm build', 'mỗi build', 'chỉ gọi build', 'builder tự', 'bước nào trước', 'builder quyết', 'builder lo', 'nằm trong builder', 'không can thiệp', 'không biết các bước', 'không gọi các bước', 'viết cứng', 'dựng gì trước'], hint: 'File lệnh có gọi từng bước không?' } ],
          model: 'Chưa hẳn, chỉ gần với Director. Director thật gọi từng bước theo trình tự. File lệnh chỉ gọi build() một lần, còn trình tự nằm bên trong build().' },
      ] },
    { id: 'bld-v4', level: 'ung-dung', s: 'pixelBuild', q: 'Giải thích `build()` này: từng dòng làm gì, và vì sao phải kiểm tra `report.errors` ở giữa?',
      points: [
        { id: 'sup', label: 'super.build() dựng phần chung trước', w: 3, any: ['super', 'lớp cha', 'class cha', 'phần chung', 'phần nền', 'build của cha', 'cha dựng', 'gọi cha', 'của cha', 'nền trước', 'hàm cha', 'lớp trên', 'dựng nền', 'code của cha'], hint: 'Dòng đầu tiên giao việc cho ai?' },
        { id: 'err', label: 'Có lỗi thì dừng, không dựng tiếp và không lưu', w: 3, any: ['trả về sớm', 'return sớm', 'thoát', 'không dựng tiếp', 'không làm tiếp', 'không chạy tiếp', 'không lưu', 'return report', 'ngừng', 'khỏi dựng', 'return luôn', 'return ngay', 'lỗi thì dừng', 'lỗi là dừng', 'dừng ngay', 'dừng luôn', 'dừng sớm', 'dừng hẳn', 'hàm dừng', 'không làm nữa', 'không đi tiếp', 'bỏ qua các bước', 'tránh lưu', 'khỏi lưu', 'không ghi đè', 'không nên dựng', 'không tiếp tục', 'kết thúc sớm', 'hỏng + không'], hint: 'Nền hỏng thì có nên đặt nhà lên không?' },
        { id: 'own', label: 'Ba bước riêng: tòa nhà, cây, ẩn hiện vật giữ chỗ', w: 2, any: ['_buildings', '_trees', 'tòa nhà', 'ba bước', '3 bước', 'nhà và cây', 'bước riêng', 'buildings', 'trees', 'dựng nhà', 'trồng cây', 'ẩn hiện', 'nhà + cây', 'thêm nhà', 'đặt nhà', 'vẽ nhà', 'thêm cây', 'các tòa', 'placeholder', 'vật giữ chỗ'], hint: 'Bản toàn khuôn viên thêm gì so với bản cổng?' },
        { id: 'rep', label: 'report là biên bản, sản phẩm là root được sửa tại chỗ', w: 2, any: ['biên bản', 'số liệu', 'thống kê', 'báo cáo kết quả', 'sửa tại chỗ', 'trên root', 'vào root', 'root + sản phẩm', 'không phải sản phẩm', 'sửa trực tiếp', 'dictionary', 'không trả scene', 'không trả về scene', 'ghi lỗi', 'danh sách lỗi', 'bản báo cáo', 'sửa thẳng', 'root được', 'gắn vào root', 'chứ không phải scene'], hint: 'Hàm trả về report. Vậy sản phẩm ở đâu?' },
      ],
      wrong: [{ any: ['trả về scene', 'trả về sản phẩm', 'return scene'], fix: '`build()` ở đây trả về `report`, không trả scene. Sản phẩm là `root` được truyền vào và sửa tại chỗ.' }],
      model: 'Dòng đầu gọi super.build để lớp cha dựng phần chung: vật giữ chỗ, nền, hàng rào, đèn, giới hạn. Kết quả nhận về là report, một biên bản gồm lỗi và số liệu, còn sản phẩm thật là cây node root được sửa tại chỗ. Nếu report có lỗi thì hàm dừng ngay, vì các bước sau dựa trên phần nền; CLI thấy lỗi cũng thoát mà không lưu, nên file cũ còn nguyên. Không có lỗi thì chạy ba bước riêng: tòa nhà, cây, và chỉnh ẩn hiện.',
      memo: 'Cha trước, kiểm lỗi, con sau.',
      follow: [
        { miss: 'rep', q: 'Hàm này trả về cái gì, và sản phẩm nằm ở đâu?', points: [
          { id: 'r', label: 'Trả về report: lỗi và số liệu', w: 5, any: ['report', 'số liệu', 'dictionary', 'biên bản', 'danh sách lỗi', 'ghi lỗi', 'báo cáo lỗi', 'lỗi và số', 'lỗi với số', 'errors', 'thông tin lỗi', 'số lượng', 'bản báo cáo', 'lỗi nếu có', 'thống kê', 'các lỗi'], hint: 'Nhìn kiểu trả về trong khai báo hàm.' },
          { id: 'root', label: 'Sản phẩm là root, sửa tại chỗ', w: 5, any: ['root', 'tham số', 'truyền vào', 'tại chỗ', 'scene có sẵn', 'đưa vào', 'sửa trực tiếp', 'scene truyền', 'có sẵn', 'sửa luôn', 'gắn node'], hint: 'Các bước thêm node vào đâu?' } ],
          model: 'Hàm trả về report, một Dictionary gồm lỗi và số liệu. Sản phẩm là root, scene được truyền vào và sửa tại chỗ.' },
        { q: 'Bản cổng chỉ là một ô vuông nhỏ. Làm sao cùng bước vẽ nền đó lại vẽ được cả khuôn viên?', points: [
          { id: 'area', label: 'Các bước đọc biến area', w: 5, any: ['area', 'vùng', 'khu vực', 'phạm vi', 'kích thước', 'hình chữ nhật', 'diện tích', 'khung của'], hint: 'Bước vẽ nền biết giới hạn từ biến nào?' },
          { id: 'init', label: 'Lớp con tính lại area trong _init()', w: 5, any: ['_init', 'campus_area', 'gán lại', 'tính lại', 'constructor', 'hàm khởi tạo', 'đổi area', 'thay area', 'mở rộng', 'khởi tạo', 'area + mới', 'gán area', 'gán bằng', 'đặt lại', 'ghi đè giá trị', 'lớn hơn', 'giá trị mới', 'class con đổi', 'lớp con đổi', 'rộng hơn'], hint: 'Xem hàm khởi tạo của CampusPixelBuilder.' } ],
          model: 'Các bước vẽ nền, hàng rào, đèn, giới hạn ở lớp cha đều đọc biến area. CampusPixelBuilder tính lại area trong _init bằng campus_area, nên cùng code đó vẽ cả khuôn viên.' },
      ] },
    { id: 'bld-v5', level: 'tinh-huong', q: 'Giả sử cần đặt thêm ghế đá trên bản đồ khuôn viên theo dữ liệu bố cục. Em sửa ở đâu, và bản demo cổng có bị ảnh hưởng không?',
      points: [
        { id: 'step', label: 'Viết thêm một bước (phương thức) trong CampusPixelBuilder', w: 4, any: ['thêm một bước', 'thêm bước', 'bước mới', 'thêm hàm', 'hàm mới', 'viết hàm', 'phương thức mới', 'thêm phương thức', 'thêm một hàm', 'thêm một phương thức', 'hàm riêng', '_benches', 'viết thêm', 'method mới', 'thêm method', 'tạo hàm', 'một hàm', 'một method', 'trong campuspixelbuilder', 'ở campuspixelbuilder'], hint: 'Tòa nhà và cây được thêm bằng cách nào?' },
        { id: 'call', label: 'Gọi bước đó trong build() sau super.build()', w: 3, any: ['trong build', 'sau super', 'build()', 'gọi + build', 'hàm build', 'trong hàm build', 'cuối build', 'sau khi super', 'build gọi', 'gọi nó sau', 'sau phần nền', 'thêm một dòng gọi'], hint: 'Viết hàm rồi, ai gọi nó và lúc nào?' },
        { id: 'keep', label: 'Demo cổng không đổi vì dùng lớp cha', w: 3, any: ['không ảnh hưởng', 'không bị ảnh hưởng', 'không đổi', 'không thay đổi', 'giữ nguyên', 'không sửa gatedemobuilder', 'không sửa lớp cha', 'vẫn như cũ', 'không đụng tới', 'không đụng đến', 'không bị gì', 'không sao', 'như trước', 'y như', 'y nguyên', 'vẫn vậy', 'như ban đầu', 'không dính', 'không liên quan', 'không sao cả', 'vẫn chạy', 'không biết gì', 'vẫn đúng như', 'không có ghế', 'chẳng ảnh hưởng', 'không hề ảnh hưởng', 'không thấy ghế'], hint: 'gate_demo_cli.gd tạo class nào?' },
      ],
      wrong: [{ any: ['kéo ghế vào', 'đặt tay trong editor', 'đặt ghế bằng tay', 'sửa thẳng file tscn', 'sửa trực tiếp file tscn'], fix: 'Không sửa tay `CampusPixelArt.tscn`: file này do công cụ sinh, lần dựng sau có thể xóa phần đặt tay. Sửa builder hoặc dữ liệu rồi chạy lại CLI.' }],
      model: 'Em viết thêm một bước trong CampusPixelBuilder, giống cách làm của hàm trồng cây: đọc bản ghi ghế từ dữ liệu, tạo node, đặt vị trí. Rồi gọi bước đó trong build, sau super.build. Bản demo cổng không ảnh hưởng vì nó dùng thẳng lớp cha GateDemoBuilder. Em cũng phải thêm đường dẫn node mới vào snapshot để CLI nhận ra thay đổi, sau đó chạy lại CLI. Em không đặt tay vào scene sinh tự động.',
      memo: 'Thêm một bước, gọi trong build(), nhớ snapshot().',
      follow: [
        { miss: 'keep', q: 'Nếu em viết bước ghế đá vào `GateDemoBuilder` thì sao?', points: [
          { id: 'both', label: 'Cả demo cổng lẫn khuôn viên đều có bước đó', w: 10, any: ['cả hai', 'demo cổng cũng', 'cả demo', 'cũng có ghế', 'cũng bị', 'cả 2', 'lớp con cũng', 'ảnh hưởng demo', 'ảnh hưởng cả', 'hai bên đều', 'hai bản đều', 'cổng cũng', 'demo cũng', 'cũng mọc', 'cũng dựng ghế', 'đều có ghế', 'cả cổng', 'hai nơi', 'hai scene', 'cả bản cổng', 'demo có', 'ở cổng', 'kể cả demo', 'cũng dính', 'dính luôn', 'không chỉ khuôn viên'], hint: 'Ai dùng lớp cha?' } ],
          model: 'Khi đó cả hai bản đều chạy bước này, vì demo cổng dùng thẳng lớp cha còn khuôn viên gọi super.build().' },
        { q: 'Em thêm bước, chạy CLI, màn hình in “no changes” và file không đổi. Vì sao?', points: [
          { id: 'snap', label: 'snapshot() chỉ so các đường dẫn liệt kê sẵn', w: 7, any: ['snapshot', 'đường dẫn', 'danh sách', 'so sánh thiếu', 'không được so', 'liệt kê', 'list', 'khai báo', 'không nằm trong', 'không so', 'chỉ so', 'không biết có', 'không theo dõi', 'không nhìn', 'so sánh', 'không có trong'], hint: 'CLI dựa vào hàm nào để biết có thay đổi?' },
          { id: 'fix', label: 'Thêm đường dẫn node mới vào danh sách đó', w: 3, any: ['thêm đường dẫn', 'thêm vào snapshot', 'thêm node', 'bổ sung', 'thêm path', 'cập nhật snapshot', 'thêm vào danh sách', 'khai thêm', 'thêm vào list', 'thêm + đường dẫn', 'thêm vào đó', 'đưa vào danh sách', 'khai báo thêm', 'đăng ký', 'thêm nó vào', 'cho vào danh sách'], hint: 'Phải sửa gì để nó nhìn thấy ghế?' } ],
          model: 'Vì snapshot chỉ so những đường dẫn được liệt kê sẵn. Node ghế nằm ngoài danh sách nên hai bản giống nhau. Phải thêm đường dẫn node mới vào danh sách.' },
      ] },
    { id: 'bld-v6', level: 'tinh-huong', s: 'ensure', q: 'Một bạn trong nhóm mở `CampusPixelArt.tscn`, kéo một tòa nhà sang chỗ khác rồi lưu. Sau đó chuyện gì xảy ra, và bạn ấy nên làm thế nào?',
      points: [
        { id: 'lost', label: 'Lần dựng sau sẽ xóa và đặt lại theo dữ liệu, chỉnh tay bị mất', w: 4, any: ['bị mất', 'mất chỉnh sửa', 'mất hết', 'ghi đè', 'bị xóa', '_clear', 'đặt lại', 'về chỗ cũ', 'vị trí cũ', 'dựng lại từ dữ liệu', 'trở về', 'chỗ cũ', 'coi như mất', 'không còn', 'xóa hết', 'mất công', 'bị đè', 'đè lên', 'mất luôn', 'mất tiêu', 'mất sạch', 'không giữ được', 'bị thay', 'quay về', 'nằm lại', 'bị dựng lại', 'theo dữ liệu cũ', 'biến mất', 'xóa đi', 'công cốc'], hint: 'Bước dựng tòa nhà làm gì với các node con cũ?' },
        { id: 'chk', label: '--check / kiểm tra tự động báo scene không khớp', w: 3, any: ['--check', 'check', 'kiểm tra tự động', 'stale', 'không khớp', 'ci', 'báo lỗi', 'lỗi thời', 'phát hiện', 'ci báo', 'báo đỏ', 'bị đỏ', 'báo khác', 'báo sai', 'test báo', 'báo lệch'], hint: 'Trước khi dựng lại, có gì phát hiện scene lệch dữ liệu không?' },
        { id: 'right', label: 'Sửa dữ liệu/builder, hoặc thêm phần làm tay ở main.tscn', w: 3, any: ['sửa dữ liệu', 'dữ liệu nguồn', 'dữ liệu bố cục', 'sửa builder', 'main.tscn', 'main scene', 'scene kế thừa', 'đổi dữ liệu', 'chỉnh dữ liệu', 'sửa file dữ liệu', 'sửa json', 'file dữ liệu', 'sửa + dữ liệu', 'sửa data', 'scene main', 'sửa tọa độ', 'đổi tọa độ', 'sửa ở dữ liệu', 'sửa trong dữ liệu', 'sửa file json', 'sửa nguồn', 'từ dữ liệu', 'chạy lại cli', 'chạy lại tool', 'chạy lại builder'], hint: 'Đâu là nguồn thật của vị trí tòa nhà? Đồ làm tay để ở scene nào?' },
      ],
      wrong: [{ any: ['không sao', 'giữ được chỉnh sửa', 'chỉnh sửa vẫn còn', 'chỉnh tay vẫn còn', 'tòa nhà vẫn ở chỗ mới', 'không có gì xảy ra'], fix: 'Không giữ được. Bước dựng tòa nhà gọi `_clear()` xóa hết node con rồi tạo lại theo dữ liệu.' }],
      model: 'File đó do công cụ sinh ra nên không được sửa tay. Kiểm tra tự động chạy CLI với --check sẽ báo scene không khớp với dữ liệu. Còn khi ai đó dựng lại, bước dựng tòa nhà xóa các node con cũ rồi tạo lại theo dữ liệu, nên phần chỉnh tay bị mất. Cách đúng là sửa dữ liệu nguồn hoặc builder rồi chạy lại CLI. Nếu là nội dung làm tay thì đặt trong main.tscn, scene kế thừa khuôn viên, vì builder không động tới file đó.',
      memo: 'Đồ máy sinh thì sửa nguồn, đồ làm tay để ở main.tscn.',
      follow: [
        { miss: 'right', q: 'Vậy các tòa nhà hoàn chỉnh được nhóm đặt ở đâu để không bị builder xóa?', points: [
          { id: 'main', label: 'Trong main.tscn, kế thừa CampusPixelArt.tscn', w: 10, any: ['main.tscn', 'main scene', 'scene kế thừa', 'scene con', 'kế thừa campuspixelart', 'scene khác', 'scene riêng', 'scene main', 'scene chính', 'main kế thừa', 'file main', 'scene cha con', 'scene của game'], hint: 'Scene màn chơi của khuôn viên là file nào?' } ],
          model: 'Trong main.tscn. Scene này kế thừa CampusPixelArt.tscn và ẩn các tòa nháp, nên dựng lại không ảnh hưởng.' },
        { q: 'Chạy công cụ hai lần liên tiếp thì có bị hai lớp cây chồng nhau không?', points: [
          { id: 'no', label: 'Không, kết quả giống hệt', w: 5, any: ['không bị chồng', 'không bị trùng', 'không chồng', 'không trùng', 'giống nhau', 'giống hệt', 'như nhau', 'không ạ', 'idempotent', 'cùng kết quả', 'một lớp cây', 'vẫn vậy', 'dạ không', 'y chang', 'y như cũ', 'y hệt', 'cũng vậy', 'vẫn chỉ có một', 'không có thay đổi', 'vẫn như', 'cùng một kết quả', 'không đổi', 'không thay đổi', 'không tăng', 'không nhân đôi', 'như cũ', 'không đâu', 'không bị nhân đôi', 'không bị thêm', 'không bị gấp đôi'], hint: 'Kết quả lần hai so với lần một thế nào?' },
          { id: 'why', label: 'Vì xóa node cũ trước và dùng lại node cha có sẵn', w: 5, any: ['xóa', '_clear', '_ensure', 'clear', 'dọn cây', 'dọn sạch', 'dọn node', 'dọn hết', 'dọn trước', 'dùng lại node', 'dùng lại cái', 'xài lại', 'dọn cũ', 'làm sạch', 'tìm lại node', 'node có sẵn', 'bỏ cây cũ', 'thay thế', 'gỡ cây', 'gỡ hết', 'gỡ bỏ'], hint: 'Bước trồng cây làm gì đầu tiên?' } ],
          model: 'Không. _ensure dùng lại node cha đã có, _clear xóa cây cũ trước khi thêm, nên chạy bao nhiêu lần cũng ra cùng kết quả.' },
      ] },
    { id: 'bld-v7', level: 'phan-bien', kind: 'bay', s: 'pixelBuild', q: 'Trong code của em, class con gọi class cha dựng phần chung, rồi tự làm thêm vài bước. Tôi thấy đây chỉ là kế thừa, hoặc cùng lắm là Template Method. Sao em gọi là Builder?',
      points: [
        { id: 'tm', label: 'Không phải Template Method: ở đây class con gọi class cha, không phải cha gọi xuống con', w: 4, any: ['lớp cha không gọi', 'class cha không gọi', 'cha không gọi', 'con gọi cha', 'con gọi lên', 'lớp con gọi lớp cha', 'class con gọi class cha', 'con chủ động gọi', 'không ghi đè bước', 'không có hook', 'không có bước nào + ghi đè', 'chiều gọi', 'ở đây ngược lại', 'thì ngược lại', 'chiều ngược', 'không override bước', 'hollywood', 'cha gọi xuống', 'cha không biết', 'cha không hề biết', 'con gọi ngược', 'con + override + cả hàm build', 'con override build', 'con ghi đè build', 'kêu super', 'ngược chiều', 'cha gọi con', 'cha phải gọi', 'ngược lại với template', 'cha không chừa', 'lớp cha không', 'cha đâu có gọi', 'không có khung', 'từ con lên cha', 'từ dưới lên', 'class cha gọi', 'lớp cha gọi', 'gọi xuống', 'ngược lại', 'con đi gọi'], hint: 'Trong Template Method, ai gọi ai? Ở đây thì sao?' },
        { id: 'int', label: 'Gọi là Builder vì mục đích: dựng một sản phẩm phức tạp qua nhiều bước', w: 4, any: ['ý định', 'mục đích', 'sản phẩm phức tạp', 'đối tượng phức tạp', 'scene phức tạp', 'dựng + nhiều bước', 'tạo + nhiều bước', 'dựng + từng bước', 'tạo + từng bước', 'tách việc dựng', 'tách cách dựng', 'intent', 'ráp + scene', 'từng phần + scene', 'lắp + scene', 'dựng scene', 'dựng một scene', 'nhiều bước', 'từng bước', 'sản phẩm lớn', 'lắp ráp', 'ráp từng', 'tách khỏi', 'dựng một', 'dựng bản đồ', 'dựng khuôn viên', 'tạo ra bản đồ', 'tạo bản đồ', 'ra một sản phẩm', 'tạo ra một sản phẩm', 'tạo sản phẩm', 'ra bản đồ', 'ra một bản đồ', 'ra cái bản đồ', 'ra một cái bản đồ', 'bản đồ hoàn chỉnh', 'món đồ'], hint: 'Làm xong các bước đó thì được cái gì?' },
        { id: 'adm', label: 'Tự nhận đây là biến thể, kế thừa chỉ để dùng lại phần chung', w: 2, any: ['biến thể', 'không chuẩn', 'chưa chuẩn', 'thừa nhận', 'đúng là kế thừa', 'kế thừa để dùng lại', 'dùng lại bước', 'tái sử dụng', 'chưa đầy đủ', 'thiếu director', 'không có director', 'kế thừa chỉ là', 'kế thừa chỉ để', 'kế thừa ở đây chỉ', 'xài lại', 'dùng lại code', 'dùng lại hàm', 'không đủ thành phần', 'chưa đủ', 'không đủ', 'thiếu interface', 'không có interface', 'chỉ là cách tái', 'đúng là có kế thừa', 'công nhận', 'không hoàn chỉnh', 'chưa hoàn chỉnh', 'không có builder trừu tượng', 'dùng lại phần chung', 'dùng chung phần', 'thiếu vai'], hint: 'So với Builder chuẩn, game còn thiếu vai nào?' },
      ],
      wrong: [
        { any: ['đúng, đây là template method', 'đồng ý đây là template method', 'dạ đây là template method', 'nên đây là template method', 'nói đúng đây chính là template method', 'dạ đây chính là template method', 'dạ chính là template method', 'thật ra là template method', 'thực ra là template method', 'đây đúng là template method', 'nó đúng là template method', 'nên chính là template method'], fix: 'Không phải. Template Method cần lớp cha gọi xuống bước mà lớp con ghi đè. Ở đây lớp con gọi lên `super.build()`, lớp cha không gọi bước nào của lớp con.' },
        { any: ['ở đây class cha gọi xuống', 'ở đây lớp cha gọi xuống', 'ở đây cha gọi xuống', 'ở đây class cha gọi class con', 'ở đây cha gọi con', 'của em class cha gọi xuống', 'của em cha gọi xuống'], fix: 'Ngược rồi. Trong game, class con gọi class cha. Class cha gọi xuống class con mới là Template Method.' },
        { any: ['đúng chuẩn builder', 'hoàn toàn đúng chuẩn', 'vẫn là builder chuẩn', 'nó là builder chuẩn', 'chính là builder chuẩn', 'vẫn là builder đầy đủ', 'khẳng định đây là builder', 'dạ đây là builder chuẩn', 'theo em đây là builder chuẩn', 'đây là builder chuẩn vì', 'đây là builder chuẩn rồi', 'đây đúng là builder chuẩn'], fix: 'Đừng nhận là chuẩn. Báo cáo ghi **biến thể**: không có Builder trừu tượng, không có Director độc lập.' },
      ],
      model: 'Thưa thầy, đúng là ở đây có kế thừa, nhưng kế thừa chỉ để dùng lại phần chung. Đây không phải Template Method, vì chiều gọi ngược lại. Template Method cần class cha giữ khung và gọi xuống bước do class con viết. Còn ở đây class con gọi class cha rồi làm thêm. Nhóm em gọi là Builder vì mục đích: dựng một sản phẩm phức tạp là bản đồ trường, qua nhiều bước, và nơi ra lệnh không cần biết bên trong. Vì không có Director riêng và kiểu Builder chung nên nhóm em chỉ nhận là biến thể.',
      memo: 'Con gọi cha thì không phải Template Method; dựng sản phẩm qua nhiều bước thì là Builder.',
      follow: [
        { miss: 'tm', q: 'Muốn đoạn này thành Template Method thật thì phải sửa thế nào?', points: [
          { id: 'hook', label: 'Lớp cha gọi một hook/bước trong build()', w: 5, any: ['hook', 'lớp cha gọi', 'class cha gọi', 'cha gọi', 'bước rỗng', 'phương thức rỗng', 'trong build của', 'hàm trống', 'hàm rỗng', 'bước trống', 'chỗ trống', 'hàm ảo', 'để trống', 'gọi hàm con', 'cha chừa', 'khung ở cha', 'khung nằm ở cha', 'cha giữ khung', 'cha phải gọi'], hint: 'Khung nằm ở đâu, và khung phải gọi cái gì?' },
          { id: 'ov', label: 'Lớp con chỉ ghi đè bước đó, không ghi đè build()', w: 5, any: ['ghi đè bước', 'ghi đè hook', 'override', 'lớp con ghi đè', 'con ghi đè', 'không ghi đè build', 'class con ghi đè', 'ghi đè nó', 'viết lại hàm đó', 'viết lại bước', 'con viết lại', 'bỏ hàm build', 'thay vào đó viết lại', 'con điền', 'con cài đặt', 'con viết', 'con định nghĩa', 'không đụng vào build', 'không sửa build'], hint: 'Lớp con còn cần viết build() không?' } ],
          model: 'Lớp cha phải gọi một hook, ví dụ một bước thêm chi tiết, ngay trong build. Lớp con chỉ ghi đè hook đó và không ghi đè build nữa.' },
        { q: 'Nếu cho em viết lại thành Builder chuẩn, em sẽ làm gì, và có đáng không?', points: [
          { id: 'how', label: 'Tách kiểu Builder trừu tượng với các bước công khai và một Director', w: 6, any: ['director', 'interface', 'lớp trừu tượng', 'class trừu tượng', 'builder trừu tượng', 'abstract', 'lớp cha chung', 'giao diện builder', 'kiểu chung'], hint: 'Hai vai trò nào đang thiếu?' },
          { id: 'worth', label: 'Chưa đáng khi mới có một biểu diễn', w: 4, any: ['chưa đáng', 'không đáng', 'chưa cần', 'không cần', 'một biểu diễn', 'phức tạp hơn', 'khi có thêm', 'khi cần', 'hơi phí', 'phí công', 'một kiểu', 'một loại', 'chưa muộn', 'rườm rà', 'nếu sau này', 'là thừa', 'bị thừa', 'hơi thừa', 'dư thừa', 'thừa thãi', 'một dạng', 'chỉ có một', 'mỗi một', 'chưa có builder thứ hai', 'vẽ thêm', 'tốn công', 'chưa tới lúc', 'khi nào có', 'khi nào cần', 'không cần thiết', 'để sau', 'hơi dư'], hint: 'Hiện có bao nhiêu kiểu sản phẩm cho cùng quy trình?' } ],
          model: 'Em sẽ tách một kiểu Builder trừu tượng có các bước công khai và một Director giữ trình tự. Nhưng hiện chỉ có một dạng sản phẩm nên chưa đáng, chỉ làm khi cần biểu diễn thứ hai.' },
      ] },
    { id: 'bld-v8', level: 'phan-bien', q: 'Không có interface Builder, không có Director, người chơi cũng không bao giờ chạy đoạn code này. Vậy có tính là game áp dụng Builder không?',
      points: [
        { id: 'admit', label: 'Thừa nhận thiếu Builder trừu tượng và Director, là biến thể', w: 4, any: ['biến thể', 'thừa nhận', 'chưa đầy đủ', 'không đầy đủ', 'không chuẩn', 'chưa chuẩn', 'thiếu director', 'đúng là không có', 'thầy nói đúng', 'đúng là thiếu', 'không phải builder chuẩn', 'công nhận', 'em nhận là', 'thầy đúng', 'không đủ như', 'chưa đủ', 'không phải chuẩn', 'không đủ', 'thiếu interface', 'không hoàn chỉnh', 'chưa hoàn chỉnh'], hint: 'Báo cáo xếp mức độ nào, và vì sao?' },
        { id: 'prod', label: 'Vẫn tính: sản phẩm của nó nằm trong game, main.tscn kế thừa', w: 3, any: ['main.tscn', 'sản phẩm + game', 'scene + game dùng', 'người chơi + scene', 'người chơi vẫn dùng', 'game nạp', 'kế thừa campuspixelart', 'kết quả + game', 'game dùng kết quả', 'được dùng trong game', 'người chơi vẫn thấy', 'người chơi thấy', 'người chơi đi lại', 'người chơi + đi trong', 'có mặt trong game', 'nằm trong game', 'người chơi nạp', 'scene + game', 'kết quả + người chơi', 'sản phẩm + người chơi', 'người chơi + bản đồ đó', 'game vẫn dùng', 'người chơi vẫn đi', 'bản đồ trong game'], hint: 'Người chơi không chạy công cụ, nhưng họ dùng cái gì?' },
        { id: 'dev', label: 'Pattern nói về cấu trúc code, không đòi hỏi chạy lúc chơi', w: 3, any: ['cấu trúc', 'không yêu cầu', 'không quy định', 'không bắt buộc', 'thiết kế code', 'thời điểm chạy', 'ý định', 'tổ chức code', 'không phụ thuộc', 'lúc nào chạy', 'chạy lúc nào', 'không quan trọng chạy', 'không bắt', 'đâu có bắt', 'đâu bắt', 'không đòi hỏi', 'sắp xếp class', 'cách tổ chức', 'cách sắp xếp', 'chạy ở đâu', 'chạy ở máy', 'không cần chạy', 'cách viết code', 'cách chia class', 'mã nguồn', 'cách thiết kế', 'không nói phải chạy', 'không nói gì về', 'lúc nào cũng được', 'chạy khi nào', 'đâu cần chạy', 'không nhất thiết', 'cách tạo'], hint: 'Định nghĩa pattern có nói code phải chạy vào lúc nào không?' },
      ],
      wrong: [
        { any: ['chuẩn gof hoàn toàn', 'đáp ứng đầy đủ', 'vẫn là builder chuẩn', 'nó là builder chuẩn', 'đúng builder chuẩn', 'làm đúng chuẩn builder', 'khẳng định đây là builder', 'dạ đây là builder chuẩn', 'theo em đây là builder chuẩn', 'đây là builder chuẩn vì', 'đây là builder chuẩn rồi', 'có đầy đủ như gof'], fix: 'Đừng khẳng định là chuẩn. Hãy nói thẳng: biến thể, thiếu Builder trừu tượng và Director độc lập.' },
        { any: ['chạy khi người chơi vào', 'chạy mỗi khi người chơi', 'chạy mỗi lần người chơi', 'chạy khi vào game'], fix: 'Builder chỉ chạy lúc phát triển. Người chơi nạp scene đã lưu.' },
      ],
      model: 'Thầy nói đúng: đây không phải Builder chuẩn, nên báo cáo ghi là biến thể, thiếu Builder trừu tượng và Director độc lập. Em cũng nói rõ đây là công cụ lúc phát triển, người chơi không chạy nó. Nhưng pattern nói về cấu trúc và ý định của code, không quy định code phải chạy lúc nào. Sản phẩm của builder có trong game thật: main.tscn, scene khuôn viên người chơi vào, kế thừa CampusPixelArt.tscn. Vì vậy nhóm vẫn tính, với đúng mức độ là biến thể.',
      memo: 'Nhận thiếu gì, rồi chỉ vào sản phẩm.',
      follow: [
        { miss: 'prod', q: 'Vậy người chơi nhận được gì từ công cụ này?', points: [
          { id: 'scene', label: 'Scene đã dựng, qua main.tscn', w: 10, any: ['scene', 'main.tscn', 'bản đồ', 'khuôn viên', 'va chạm', 'campuspixelart', 'map', 'khung cảnh', 'hàng rào', 'nền đất'], hint: 'Kết quả của build() được lưu thành gì?' } ],
          model: 'Họ nhận scene khuôn viên đã dựng sẵn: main.tscn kế thừa CampusPixelArt.tscn, gồm vật va chạm, đèn và một phần cây.' },
        { q: 'Báo cáo ghi ảnh khuôn viên là “sản phẩm của Builder”. Các tòa nhà đẹp trong ảnh có phải do Builder tạo không?', points: [
          { id: 'no', label: 'Không, bản hoàn chỉnh được thêm tay ở main.tscn', w: 6, any: ['không do builder', 'làm tay', 'thêm tay', 'đặt tay', 'vẽ tay', 'main.tscn', 'chưa chính xác', 'chưa đúng', 'không phải ạ', 'không phải do', 'không phải builder', 'không phải của builder', 'dạ không', 'thủ công', 'tự tay', 'gắn tay', 'chưa chuẩn', 'không ạ', 'do tụi em', 'do nhóm em', 'do nhóm vẽ', 'gắn thêm', 'đặt thêm', 'chú thích sai', 'ghi chưa đúng', 'bằng tay'], hint: 'So hai file: CampusPixelArt.tscn và main.tscn.' },
          { id: 'draft', label: 'Builder chỉ tạo 7 tòa nháp, đã bị ẩn', w: 4, any: ['nháp', 'draft', 'bị ẩn', 'ẩn đi', 'đã ẩn', 'bản tạm', 'tòa tạm', 'nhà tạm', 'bản phác', 'phác thảo', 'giấu đi', 'bị giấu', 'tắt hiển thị', 'tắt đi', 'tạm thời', 'sơ sài', 'bản thô', 'ẩn hết', 'cho ẩn', 'bị tắt', 'khối đơn giản', 'giữ chỗ', 'che đi'], hint: 'Tòa nhà do builder tạo giờ ra sao?' } ],
          model: 'Không phải ạ, chú thích đó chưa chính xác. Builder tạo 7 tòa nhà nháp và chúng bị ẩn trong main.tscn; các tòa hoàn chỉnh được thêm tay ở đó. Nền và hàng rào của builder này cũng bị che hoặc ẩn. Phần game còn dùng trực tiếp là va chạm, đèn, cổng A và 13 cây.' },
      ] },
  ],

  cheat: {
    say: 'Dựng bản đồ trường từ dữ liệu. `CampusPixelBuilder` dựng từng bước, dùng lại phần chung của class cha `GateDemoBuilder`. Lập trình viên chạy `campus_pixel_cli.gd` để dựng, rồi lưu thành `CampusPixelArt.tscn`.',
    keys: ['`super.build()` → kiểm lỗi → `_buildings()` → `_trees()` → `_placeholder_visibility()`', '`build()` trả về `report`; sản phẩm là `root` được sửa tại chỗ', 'Công cụ lúc phát triển: người chơi chỉ nhận scene đã dựng'],
    admit: 'Biến thể: không có Builder trừu tượng, không có Director độc lập, thứ tự cố định trong `build()`.',
    trap: '“Có class cha, class con, vậy là Template Method?” → Không. Ở đây class con gọi class cha, còn Template Method thì class cha gọi xuống class con. Gọi là Builder vì một object riêng dựng bản đồ qua nhiều bước. Kế thừa chỉ để dùng lại phần chung, nên nhóm em chỉ nhận là biến thể.',
  },
};
