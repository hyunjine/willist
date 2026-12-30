import Foundation

/// AI 를 못 쓸 때 카테고리 이름의 낱말로 썸네일을 고르는 목록.
nonisolated enum CategoryWordList {
    /// 이름에 아는 낱말이 있으면 그 썸네일. 한국어는 중심 낱말이 뒤에 오므로 뒤에서부터 찾는다.
    /// (예: "카메라 가방" → 가방)
    static func thumbnail(for name: String) -> CategoryThumbnail? {
        let words = name.precomposedStringWithCanonicalMapping.lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
        // "옷 쇼핑" 이 쇼핑이 되지 않게 물건을 가리키는 낱말을 먼저 찾는다.
        return thumbnail(for: words, in: table) ?? thumbnail(for: words, in: genericTable)
    }

    private typealias Table = [String: CategoryThumbnail]

    private static func thumbnail(for words: [String], in table: Table) -> CategoryThumbnail? {
        for end in words.indices.reversed() {
            // "반려 동물" 처럼 띄어 쓴 것부터 찾는다.
            for start in 0..<end {
                if let found = find(words[start...end].joined(), in: table) { return found }
            }
            if let found = find(words[end], in: table) ?? findEnding(of: words[end], in: table) { return found }
        }
        return nil
    }

    // MARK: 낱말 찾기

    /// 뜻을 더하지 않는 뒷말. 긴 것이 앞.
    private static let suffixes = [
        "위시리스트", "아이템", "리스트", "컬렉션", "용품", "제품", "상품", "물품", "소품", "장비", "도구", "기구", "기기",
        "세트", "쇼핑", "목록", "모음", "관련", "종류", "템", "류", "들", "용",
    ]

    /// 한 글자이지만 "겨울옷" 처럼 뒤에 붙어도 뜻이 그대로인 낱말. "책" 은 "산책" 이 있어 넣지 않는다.
    private static let safeSingleEndings: Set<String> = ["옷"]

    /// 낱말 전체가 같은 것. 뒷말이나 영어 복수형은 떼고 본다.
    private static func find(_ word: String, in table: Table) -> CategoryThumbnail? {
        if let found = table[word] { return found }
        for singular in singulars(of: word) {
            if let found = table[singular] { return found }
        }
        guard !suffixes.contains(word),
              let suffix = suffixes.first(where: { word.hasSuffix($0) && word.count > $0.count }) else { return nil }
        return table[String(word.dropLast(suffix.count))]
    }

    /// "겨울코트" 의 "코트" 처럼 한글 낱말의 끝이 같은 것. 앞이나 가운데는 보지 않아 "책상" 이 "책" 이 되지 않는다.
    private static func findEnding(of word: String, in table: Table) -> CategoryThumbnail? {
        guard word.allSatisfy(isHangul) else { return nil }
        return word.indices.dropFirst().lazy.map { String(word[$0...]) }
            .first { ($0.count > 1 || safeSingleEndings.contains($0)) && table[$0] != nil }
            .flatMap { table[$0] }
    }

    private static func singulars(of word: String) -> [String] {
        guard word.count > 3, word.hasSuffix("s"), word.allSatisfy(\.isASCII) else { return [] }
        var results = [String(word.dropLast())]
        if word.hasSuffix("es") { results.append(String(word.dropLast(2))) }
        if word.hasSuffix("ies") { results.append(word.dropLast(3) + "y") }
        return results
    }

    private static func isHangul(_ character: Character) -> Bool {
        character.unicodeScalars.allSatisfy { (0xAC00...0xD7A3).contains($0.value) }
    }

    private static let table = makeTable(entries)
    private static let genericTable = makeTable(genericEntries)

    private static func makeTable(_ entries: [Entry]) -> Table {
        var table: Table = [:]
        for (emojis, tint, words) in entries {
            guard let thumbnail = CategoryThumbnail(emojis: emojis, tint: tint) else { continue }
            for word in words.split(separator: " ") { table[String(word)] = thumbnail }
        }
        return table
    }

    // MARK: 목록

    /// 영어 낱말은 소문자 단수형으로, 띄어 쓰는 말은 붙여서 적는다. 같은 낱말은 한 번만 적는다.
    typealias Entry = (emojis: String, tint: CategoryThumbnail.Tint, words: String)

    static let entries: [Entry] = [
        // 옷
        ("👕👖🧢", .blue, "옷 의류 의상 패션 코디 상의 티 티셔츠 반팔 긴팔 맨투맨 후드 후드티 후드집업 니트 데일리룩 clothes clothing cloth fashion apparel outfit wear tshirt shirt top hoodie sweater knit wardrobe closet"),
        ("👖🩳👕", .blue, "바지 하의 청바지 슬랙스 반바지 데님 레깅스 팬츠 pants jeans jean trousers shorts denim leggings"),
        ("👗👠👜", .purple, "원피스 드레스 치마 스커트 여성복 블라우스 하객룩 dress skirt blouse womenswear"),
        ("🧥🧣🧤", .brown, "코트 패딩 자켓 재킷 점퍼 아우터 외투 가디건 겨울옷 목도리 머플러 장갑 coat jacket outer outerwear padding parka cardigan scarf glove"),
        ("👔👞⌚", .blue, "정장 셔츠 수트 양복 넥타이 남성복 출근룩 suit tie menswear"),
        ("🧦🩲👙", .purple, "속옷 양말 잠옷 파자마 언더웨어 스타킹 sock underwear pajama pajamas lingerie"),
        ("👙🩱🏖️", .mint, "수영복 비키니 래시가드 swimwear swimsuit bikini"),
        ("👘🎎🌸", .red, "한복 hanbok"),
        // 신발 · 가방 · 잡화
        ("👟👠👢", .brown, "신발 운동화 구두 스니커즈 부츠 샌들 슬리퍼 로퍼 슈즈 러닝화 등산화 크록스 shoe sneaker sneakers boot sandal slipper loafer footwear"),
        ("👜🎒👛", .brown, "가방 백팩 핸드백 지갑 파우치 에코백 숄더백 크로스백 bag backpack handbag purse wallet pouch tote"),
        ("🧢👒🎩", .yellow, "모자 캡 비니 볼캡 버킷햇 hat cap beanie"),
        ("👓🕶️✨", .brown, "안경 선글라스 렌즈 glasses sunglasses eyewear"),
        ("⌚⏰🕰️", .brown, "시계 손목시계 스마트워치 애플워치 watch clock smartwatch applewatch"),
        ("💍📿👑", .yellow, "주얼리 쥬얼리 보석 반지 목걸이 귀걸이 팔찌 악세사리 액세서리 악세서리 장신구 jewelry jewellery ring necklace earring bracelet accessory"),
        ("👜👓💍", .purple, "잡화 패션잡화 명품 럭셔리 luxury"),
        // 뷰티
        ("💄💅🪞", .red, "화장품 뷰티 메이크업 색조 립스틱 립 틴트 쿠션 파운데이션 네일 미용 올리브영 cosmetic cosmetics makeup beauty lipstick nail"),
        ("🧴🧼🫧", .mint, "스킨케어 기초화장품 로션 크림 선크림 세럼 앰플 토너 마스크팩 바디 바디워시 바디케어 클렌징 비누 skincare lotion cream sunscreen serum bodycare soap"),
        ("🧖💆🫧", .mint, "마사지 사우나 찜질방 온천 스파 massage sauna spa"),
        ("🌸🧴🌿", .purple, "향수 디퓨저 향 방향제 perfume fragrance diffuser scent"),
        ("💇🧴🪮", .orange, "헤어 샴푸 트리트먼트 헤어케어 미용실 헤어샵 이발소 바버샵 드라이기 고데기 머리 탈모 hair haircare shampoo"),
        // 전자기기
        ("💻🎧📱", .purple, "전자기기 전자 전자제품 디지털 테크 가젯 it it기기 애플 애플제품 기계 electronic electronics tech gadget digital device apple"),
        ("📱🔋🎧", .blue, "핸드폰 휴대폰 스마트폰 폰 아이폰 갤럭시 폰케이스 케이스 충전기 보조배터리 배터리 phone iphone smartphone galaxy case charger battery"),
        ("💻🖱️⌨️", .blue, "컴퓨터 노트북 맥북 맥 pc 피씨 데스크탑 데스크톱 키보드 마우스 모니터 태블릿 아이패드 computer laptop macbook mac desktop keyboard mouse monitor tablet ipad"),
        ("🎧🔊🎵", .purple, "이어폰 헤드폰 에어팟 헤드셋 스피커 오디오 음향 사운드바 earphone headphone airpods earbuds headset speaker audio"),
        ("📷🎞️🔭", .brown, "카메라 사진 필름 필름카메라 디카 촬영 카메라렌즈 camera photo photography film lens"),
        ("📺🔌💡", .blue, "가전 가전제품 생활가전 티비 tv 텔레비전 냉장고 세탁기 청소기 에어컨 공기청정기 가습기 선풍기 빔프로젝터 appliance television"),
        ("🎮🕹️🎲", .purple, "게임 닌텐도 스위치 플스 플레이스테이션 엑스박스 스팀 콘솔 game gaming nintendo playstation ps5 xbox steam console"),
        ("💿📦💻", .mint, "앱 어플 소프트웨어 구독 app software subscription"),
        // 책 · 문구 · 공부
        ("📚🔖✏️", .yellow, "책 도서 독서 서적 소설 에세이 시집 전자책 참고서 읽을거리 book reading novel ebook"),
        ("📖💬🦸", .orange, "만화 만화책 웹툰 코믹스 comic manga webtoon"),
        ("🧸📖🌈", .yellow, "동화책 그림책 유아책 picturebook"),
        ("✏️📒📎", .mint, "문구 문구류 문방구 학용품 필기구 펜 연필 볼펜 만년필 노트 공책 다이어리 다꾸 스티커 플래너 stationery pen pencil notebook diary planner sticker journal"),
        ("📝📚🎓", .blue, "공부 학교 학습 수업 강의 자격증 시험 문제집 교재 영어 대학교 신학기 개강 study school course class lecture textbook college"),
        ("💼📎🖥️", .blue, "회사 업무 사무 사무실 오피스 직장 일 출근 비즈니스 office work business"),
        // 집
        ("🛋️🪑🛏️", .brown, "가구 소파 의자 책장 수납장 서랍장 선반 옷장 장롱 화장대 식탁 테이블 신발장 furniture sofa chair table couch shelf drawer"),
        ("🖥️🪑💡", .brown, "책상 데스크 데스크테리어 데스크셋업 데스크세팅 작업실 서재 desk desksetup workspace workstation"),
        ("🛏️🧸🌙", .purple, "침대 침구 이불 베개 매트리스 침실 수면 숙면 토퍼 bed bedding pillow blanket mattress bedroom sleep"),
        ("🪴🛋️🖼️", .green, "인테리어 홈데코 데코 장식 집꾸미기 방꾸미기 홈스타일링 오브제 액자 포스터 커튼 러그 카펫 거실 interior homedecor decor decoration rug curtain poster livingroom"),
        ("💡🕯️🛋️", .yellow, "조명 램프 무드등 스탠드 전구 캔들 양초 light lighting lamp candle"),
        ("🏠🛋️🧺", .orange, "집 홈 우리집 내방 방 자취 자취방 원룸 신혼 신혼집 혼수 이사 새집 생활용품 살림 살림살이 리빙 home house household living room"),
        ("🎉🏠🎁", .yellow, "집들이 housewarming"),
        ("🧹🧽🧺", .mint, "청소 세탁 빨래 세제 욕실 화장실 정리 정리정돈 수납 위생 휴지 cleaning laundry bathroom storage organizer"),
        ("🍳🔪🥣", .orange, "주방 주방용품 부엌 키친 조리 조리도구 요리 요리책 냄비 후라이팬 프라이팬 밥솥 에어프라이어 레시피 쿠킹 kitchen kitchenware cooking cook cookware recipe pan pot"),
        ("🍽️🥣☕", .yellow, "그릇 식기 접시 컵 머그 머그컵 텀블러 수저 도자기 유리잔 커트러리 테이블웨어 dish tableware plate cup mug tumbler bowl cutlery"),
        ("🔨🔧🪛", .orange, "공구 연장 철물 diy 수리 목공 드릴 인두기 tool hardware repair woodworking"),
        // 음식
        ("🍱🍎🍞", .orange, "음식 먹거리 식품 식료품 먹을것 먹을거 장보기 마트 식재료 반찬 밀키트 배달 식사 밥 도시락 냉동식품 food grocery groceries meal eat"),
        ("🍽️🍜🍣", .orange, "식당 음식점 맛집 레스토랑 밥집 한식 양식 중식 분식 외식 회식 뷔페 오마카세 파인다이닝 라멘 국수 국밥 파스타 브런치 restaurant dining diner brunch"),
        ("🍕🍔🍟", .red, "피자 햄버거 버거 치킨 패스트푸드 pizza burger hamburger fastfood"),
        ("🍣🍱🍵", .red, "초밥 스시 일식 sushi"),
        ("🍪🍫🍬", .orange, "간식 과자 디저트 초콜릿 사탕 젤리 군것질 아이스크림 snack dessert chocolate candy sweet cookie"),
        ("🍰🧁🎂", .red, "케이크 케익 베이킹 제과 cake baking bakery"),
        ("🍞🥐🥯", .orange, "빵 베이커리 빵집 빵지순례 떡 bread"),
        ("🍎🍓🍊", .red, "과일 fruit"),
        ("🥬🥕🥦", .green, "채소 야채 샐러드 비건 식단 다이어트 다이어트식 vegetable salad vegan diet"),
        ("🥩🍗🔥", .red, "고기 육류 정육 한우 바베큐 meat bbq barbecue"),
        ("🦐🐟🦀", .blue, "해산물 수산물 생선 회 seafood fish"),
        ("☕🫘🥐", .brown, "커피 원두 카페 홈카페 커피머신 드립 드립백 카페투어 coffee cafe espresso"),
        ("🍵🫖🍯", .green, "홍차 녹차 찻잔 티백 다도 tea teaware"),
        ("🥤🧃🧊", .mint, "음료 음료수 주스 탄산 drink beverage juice"),
        ("🍷🍺🥃", .red, "술 주류 와인 맥주 위스키 소주 전통주 막걸리 사케 칵테일 안주 술집 와인바 칵테일바 호프 포차 이자카야 펍 alcohol wine beer whiskey whisky liquor cocktail bar pub"),
        // 건강 · 운동
        ("💊🥦💪", .green, "건강 건강식품 영양제 비타민 헬스케어 보충제 유산균 홍삼 health healthcare vitamin supplement"),
        ("💊🩹🩺", .red, "약 의약품 상비약 구급 병원 의료 medicine medical firstaid"),
        ("🏋️👟🎽", .orange, "운동 운동복 헬스 피트니스 홈트 홈트레이닝 스포츠 헬스장 짐웨어 단백질 프로틴 workout fitness gym sport exercise training protein activewear"),
        ("🧘🌿💧", .mint, "요가 필라테스 명상 스트레칭 yoga pilates meditation"),
        ("🏃👟⌚", .orange, "러닝 달리기 마라톤 조깅 running run marathon jogging"),
        ("⛳🏌️🧢", .green, "골프 골프웨어 골프복 골프채 golf"),
        ("🎾🏸🎽", .green, "테니스 배드민턴 탁구 라켓 tennis badminton"),
        ("⚽🏀⚾", .green, "축구 농구 야구 풋살 배구 볼링 공 soccer football basketball baseball volleyball ball"),
        ("🏊🥽🩱", .blue, "수영 물놀이 프리다이빙 다이빙 swimming swim diving"),
        ("🏄🌊🩴", .blue, "서핑 surfing surf"),
        ("🎿🏂🧤", .blue, "스키 스노보드 스노우보드 보드복 스키복 ski skiing snowboard"),
        ("🥾⛰️🎒", .green, "등산 등산복 등산용품 하이킹 트레킹 백패킹 산 아웃도어 hiking hike trekking backpacking outdoor mountain"),
        ("🧗⛰️🪢", .orange, "클라이밍 암벽등반 climbing"),
        ("🥊🥋💪", .red, "복싱 권투 격투기 주짓수 태권도 boxing martialarts"),
        ("🩰💃🎶", .red, "발레 댄스 춤 무용 ballet dance"),
        // 야외 · 이동
        ("🏕️🔥🎒", .green, "캠핑 차박 글램핑 텐트 캠핑카 피크닉 소풍 나들이 camping camp glamping tent picnic"),
        ("🎣🐟🌊", .blue, "낚시 루어 낚싯대 fishing"),
        ("✈️🧳🗺️", .blue, "여행 해외여행 국내여행 여행지 캐리어 트립 휴가 호캉스 호텔 숙소 펜션 에어비앤비 비행기 신혼여행 출장 travel trip travelling luggage suitcase vacation holiday hotel flight"),
        ("🗼🍜✈️", .red, "일본 도쿄 오사카 japan tokyo osaka"),
        ("🏖️🌊🍹", .mint, "바다 제주 제주도 해변 바캉스 beach sea ocean jeju"),
        ("🚗⛽🧽", .blue, "자동차 차 차량 카 세차 전기차 테슬라 드라이브 블랙박스 타이어 운전 car vehicle auto automotive tesla driving"),
        ("🏍️🪖🧤", .red, "오토바이 바이크 헬멧 스쿠터 motorcycle motorbike scooter helmet"),
        ("🚲🪖💧", .green, "자전거 라이딩 로드바이크 따릉이 킥보드 bicycle bike cycling cycle"),
        // 가족 · 동물
        ("🐶🐱🦴", .orange, "반려동물 애완동물 펫 동물 애견 애묘 pet animal"),
        ("🐶🦴🎾", .orange, "강아지 반려견 개 멍멍이 댕댕이 사료 개껌 dog puppy"),
        ("🐱🐟🧶", .orange, "고양이 반려묘 냥이 캣타워 집사 cat kitten kitty"),
        ("🐠🫧🌿", .blue, "물고기 어항 물생활 열대어 수족관 aquarium"),
        ("🐹🐰🥕", .yellow, "햄스터 토끼 소동물 hamster rabbit"),
        ("👶🍼🧸", .yellow, "육아 아기 아가 유아 출산 임신 신생아 베이비 아기옷 유아복 분유 기저귀 유모차 임산부 태교 이유식 조카 baby infant newborn parenting maternity stroller diaper"),
        ("🧒🎒🖍️", .yellow, "아이 아이들 어린이 키즈 자녀 아들 딸 초등학생 어린이집 유치원 아동복 kid child children son daughter toddler"),
        ("🧸🪀🧩", .yellow, "장난감 완구 인형 토이 toy doll plush"),
        ("🧱🤖🚀", .yellow, "레고 블록 프라모델 건담 건프라 피규어 미니어처 lego block figure figurine gundam miniature"),
        ("💐🎁💌", .red, "엄마 아빠 부모님 부모 어머니 아버지 가족 할머니 할아버지 시댁 친정 효도 어버이날 mom mother dad father parent parents family"),
        ("💑💝🌹", .red, "남편 아내 와이프 남자친구 여자친구 남친 여친 커플 연인 데이트 애인 couple date husband wife boyfriend girlfriend"),
        // 선물 · 기념일
        ("🎁🎀🎉", .red, "선물 기프트 답례품 기프티콘 친구 이벤트 gift present friend"),
        ("🎂🎁🎈", .red, "생일 생일선물 생파 birthday bday"),
        ("🎉🎈🥂", .purple, "파티 축하 기념일 졸업 입학 돌잔치 party celebration anniversary graduation"),
        ("💍👰💐", .red, "결혼 결혼식 웨딩 결혼준비 청첩장 wedding marriage bridal"),
        ("🎄🎅🎁", .green, "크리스마스 성탄절 연말 산타 christmas xmas"),
        ("🎃👻🍬", .orange, "할로윈 핼러윈 halloween"),
        ("🧧🍊🎁", .red, "설날 추석 명절 새해 newyear"),
        ("💝🍫🌹", .red, "발렌타인 발렌타인데이 화이트데이 빼빼로데이 valentine"),
        // 취미
        ("🎨🎸📷", .purple, "취미 취미생활 덕질 문화생활 hobby hobbies leisure"),
        ("🎨🖌️🖼️", .yellow, "미술 그림 드로잉 화방 물감 아트 예술 색칠 art drawing painting paint"),
        ("🧶🧵🪡", .red, "뜨개질 뜨개 뜨개실 실 자수 바느질 재봉 퀼트 공예 핸드메이드 만들기 원단 craft knitting crochet sewing embroidery yarn handmade"),
        ("🎵🎧🎤", .purple, "음악 노래 엘피 lp 바이닐 cd 음반 앨범 콘서트 공연 music album vinyl concert song"),
        ("🎸🎹🥁", .orange, "악기 통기타 일렉기타 베이스기타 피아노 드럼 바이올린 우쿨렐레 밴드 instrument guitar piano drum violin ukulele"),
        ("🎤💿💜", .purple, "아이돌 굿즈 덕후 포토카드 포카 응원봉 케이팝 kpop idol goods merch"),
        ("🎬🍿📺", .red, "영화 드라마 넷플릭스 애니 애니메이션 디즈니 movie drama netflix anime cinema disney"),
        ("🖼️🎨🏛️", .brown, "전시 전시회 미술관 박물관 갤러리 팝업 팝업스토어 exhibition museum gallery popup"),
        ("🎭🎟️🎶", .purple, "뮤지컬 연극 오페라 페스티벌 축제 티켓 musical theater theatre festival ticket"),
        ("🎢🎡🍭", .yellow, "놀이공원 테마파크 놀이동산 에버랜드 롯데월드 amusementpark themepark"),
        ("📍🗺️📸", .mint, "장소 가볼곳 갈곳 가고싶은곳 핫플 핫플레이스 명소 관광지 동네 place spot"),
        ("🎲🧩♟️", .mint, "보드게임 퍼즐 체스 카드게임 boardgame puzzle chess"),
        ("🪴🌱🌵", .green, "식물 화분 반려식물 다육 다육이 가드닝 원예 텃밭 정원 나무 씨앗 플랜테리어 plant gardening garden planter tree seed"),
        ("💐🌷🌹", .red, "꽃 꽃다발 플라워 꽃집 튤립 장미 flower bouquet"),
        ("🔮🌙✨", .purple, "타로 운세 부적 tarot"),
        ("🔭🌙⭐", .purple, "우주 천문 별 space astronomy"),
        ("🏺🪑🎞️", .brown, "빈티지 앤틱 중고 골동품 레트로 수집 수집품 vintage antique retro used collectible"),
        // 계절
        ("❄️🧣☃️", .blue, "겨울 한겨울 winter"),
        ("☀️🍉🏖️", .yellow, "여름 한여름 summer"),
        ("🌸🌷🧺", .red, "봄 spring"),
        ("🍁🍂🧥", .orange, "가을 autumn fall"),
        ("☔🌂🥾", .blue, "비 장마 우산 우비 레인부츠 rain umbrella raincoat"),
        // 그 밖
        ("💰💳📈", .green, "돈 저축 재테크 투자 주식 money finance investment"),
        ("⛪🕊️🙏", .yellow, "교회 성당 종교 절 불교 church religion"),
        ("🌱♻️🌍", .green, "친환경 제로웨이스트 에코 환경 eco zerowaste sustainable"),
    ]

    /// 물건을 가리키지 않는 낱말. 위에서 찾지 못했을 때만 본다.
    static let genericEntries: [Entry] = [
        ("⭐🛍️💝", .yellow, "위시 위시리스트 찜 관심 갖고싶은것 갖고싶은거 사고싶은것 사고싶은거 살것 살거 나중에 언젠가 필수 필수템 필요한것 wish wishlist want favorite favourite someday later 컬렉션 collection list"),
        ("🛍️🛒💳", .mint, "쇼핑 구매 구입 세일 할인 특가 핫딜 직구 해외직구 쿠팡 무신사 다이소 이케아 shopping shop buy sale deal"),
        ("📦🛍️✨", .brown, "기타 그외 그밖 나머지 이것저것 잡동사니 여러가지 etc other others misc miscellaneous stuff random"),
    ]
}
