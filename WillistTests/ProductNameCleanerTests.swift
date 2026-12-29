import Foundation
import Testing
@testable import Willist

struct ProductNameCleanerTests {
    private func name(_ title: String, _ host: String) -> String? {
        ProductNameCleaner.name(fromTitle: title, url: URL(string: "https://\(host)/p/1")!)
    }

    /// 실제로 가져온 제목
    @Test(arguments: [
        ("www.musinsa.com", "무신사 스탠다드(MUSINSA STANDARD) 릴렉스 핏 크루 넥 티셔츠 [화이트] - 사이즈 & 후기 | 무신사",
         "무신사 스탠다드 릴렉스 핏 크루 넥 티셔츠 [화이트]"),
        ("www.musinsa.com", "내셔널지오그래픽 키즈(NATIONAL GEOGRAPHIC KIDS) K231UPT270 조거우븐팬츠 C/GREY - 사이즈 & 후기 | 무신사",
         "내셔널지오그래픽 키즈 K231UPT270 조거우븐팬츠 C/GREY"),
        ("www.uniqlo.com", "젠더리스 AIRism코튼오버사이즈크루넥T(5부) | UNIQLO KR", "젠더리스 AIRism코튼오버사이즈크루넥T(5부)"),
        ("www.apple.com", "AirPods Pro 3", "AirPods Pro 3"),
        ("www.apple.com", "AirPods Pro 3 - Apple (KR)", "AirPods Pro 3"),
        ("www.apple.com", "iPhone 17 구입하기 - Apple (KR)", "iPhone 17"),
        ("www.oliveyoung.co.kr", "[약산성] 닥터디퍼런트 비타아크날 트러블 클렌징 폼 200ml(기획/단품) | 올리브영",
         "[약산성] 닥터디퍼런트 비타아크날 트러블 클렌징 폼 200ml"),
        ("ohou.se", "플랜타하임 빈켈 103 아쿠아텍스 4인용소파 | 오늘의집", "플랜타하임 빈켈 103 아쿠아텍스 4인용소파"),
        ("www.yes24.com", "세이노의 가르침 | 세이노(SayNo)  | 데이원 - 예스24", "세이노의 가르침"),
        ("www.aladin.co.kr", "[중고] 내 여자 친구는 구미호 : 감독판 (8disc)", "[중고] 내 여자 친구는 구미호 : 감독판 (8disc)"),
    ])
    func 실제_제목을_정리한다(host: String, title: String, expected: String) {
        #expect(name(title, host) == expected)
    }

    /// 쇼핑몰의 제목 형식을 따라 만든 제목
    @Test(arguments: [
        ("www.29cm.co.kr", "마르디 메크르디 플라워마르디 티셔츠 - 감도 깊은 취향 셀렉트샵 29CM", "마르디 메크르디 플라워마르디 티셔츠"),
        ("smartstore.naver.com", "[무료배송] 스탠리 퀜처 텀블러 1.18L : 캠핑고래", "스탠리 퀜처 텀블러 1.18L"),
        ("brand.naver.com", "로지텍 MX Master 3S 무선 마우스 : 로지텍 공식 브랜드스토어", "로지텍 MX Master 3S 무선 마우스"),
        ("www.nike.com", "나이키 에어 포스 1 '07 남성 신발. 나이키 코리아", "나이키 에어 포스 1 '07 남성 신발"),
        ("www.coupang.com", "곰곰 우유식빵, 420g, 1개 | 쿠팡", "곰곰 우유식빵, 420g, 1개"),
        ("item.gmarket.co.kr", "G마켓 - 농심 신라면 40개입", "농심 신라면 40개입"),
        ("www.11st.co.kr", "[11번가] 삼성전자 갤럭시 버즈3 프로", "삼성전자 갤럭시 버즈3 프로"),
        ("www.ssg.com", "[단독] 르크루제 원형냄비 20cm, 신세계적 쇼핑포털 SSG.COM", "르크루제 원형냄비 20cm"),
        ("kream.co.kr", "Jordan 1 Retro Low OG | 크림", "Jordan 1 Retro Low OG"),
        ("www.amazon.com", "Amazon.com: Kindle Paperwhite 16GB : Electronics", "Kindle Paperwhite 16GB"),
        ("ko.aliexpress.com", "USB C 케이블 100W - AliExpress 44", "USB C 케이블 100W"),
        ("www.ikea.com", "BILLY 빌리 책장, 화이트, 80x28x202 cm - IKEA", "BILLY 빌리 책장, 화이트, 80x28x202 cm"),
        ("example.com", "Ben &amp; Jerry&#39;s 파인트", "Ben & Jerry's 파인트"),
    ])
    func 형식에_맞춘_제목을_정리한다(host: String, title: String, expected: String) {
        #expect(name(title, host) == expected)
    }

    @Test(arguments: [
        ("www.musinsa.com", "무신사 스탠다드 와이드 슬랙스"),
        ("www.musinsa.com", "나이키 에어맥스 - 나이키"),
        ("www.nike.com", "에어 조던 1 로우 - 블랙"),
        ("example.com", "나이키 | 에어포스 1"),
        ("example.com", "[애플] 에어팟 맥스"),
        ("example.com", "후지필름 X-T5 바디"),
        ("example.com", "여행 지도 - 한국"),
        ("example.com", "에러 없는 엑셀 가이드"),
        ("example.com", "Dr.Jart 크림 50ml"),
        ("www.29cm.co.kr", "캐시미어 니트 - 크림"),
        ("www.29cm.co.kr", "캐시미어 니트 [크림]"),
        ("www.yes24.com", "알라딘"),
        ("example.com", "갤럭시 S25+ (256GB)"),
        ("example.com", "'07 에디션 후드"),
        ("example.com", "1984"),
        ("example.com", "상품권 지갑"),
    ])
    func 상품명_자체는_깎지_않는다(host: String, title: String) {
        #expect(name(title, host) == title)
    }

    @Test(arguments: [
        ("www.coupang.com", "Access Denied"),
        ("www.coupang.com", "쿠팡!"),
        ("www.musinsa.com", "Attention Required! | Cloudflare"),
        ("www.musinsa.com", "무신사"),
        ("www.oliveyoung.co.kr", "잠시만 기다려 주세요 - 올리브영"),
        ("www.29cm.co.kr", "모든 취향 곁에, 29CM"),
        ("www.kurly.com", "컬리 - 마켓컬리, 뷰티컬리"),
        ("www.amazon.com", "Amazon.com"),
        ("www.nike.com", "나이키 매장. 신발, 의류 및 장비."),
        ("www.ikea.com", "좋은 품질과 합리적인 가격의 제품 쇼핑"),
        ("www.ikea.com", "좋은 품질과 합리적인 가격의 제품 쇼핑 - IKEA"),
        ("ohou.se", "라이프스타일 슈퍼앱, 오늘의집"),
        ("www.uniqlo.com", "유니클로 공식 온라인 스토어"),
        ("www.dyson.co.kr", "Dyson"),
        ("example.com", "404 Not Found"),
        ("example.com", "페이지를 찾을 수 없습니다"),
        ("example.com", "로그인"),
        ("example.com", " | - "),
        ("example.com", ""),
    ])
    func 상품명이_없으면_nil(host: String, title: String) {
        #expect(name(title, host) == nil)
    }

    @Test func 너무_긴_이름은_단어_경계에서_자른다() throws {
        let title = Array(repeating: "단어들", count: 40).joined(separator: " ")
        let result = try #require(name(title, "example.com"))
        #expect(result.count <= ProductNameCleaner.maxLength)
        #expect(result.hasSuffix("단어들"))
    }

    @Test(arguments: [
        ("나이키 에어포스 1 https://www.nike.com/kr/t/1", "나이키 에어포스 1"),
        ("https://www.nike.com/kr/t/1 나이키 에어포스 1", "나이키 에어포스 1"),
        ("[무신사] 릴렉스 핏 크루 넥 티셔츠\nhttps://musinsa.com/1", "릴렉스 핏 크루 넥 티셔츠"),
        ("쿠팡을 추천합니다!\n곰곰 우유식빵 420g\nhttps://link.coupang.com/a/1", "곰곰 우유식빵 420g"),
        ("129,000원\n'에어 조던 1 로우'\nmusinsa.com/products/1", "에어 조던 1 로우"),
        ("[오늘의집] 이 상품 어때요?\nhttps://ohou.se/1", nil),
        ("https://www.nike.com/kr/t/1", nil),
        ("www.nike.com/kr/t/1", nil),
        ("쿠팡!\nhttps://link.coupang.com/a/1", nil),
        ("", nil),
    ])
    func 공유된_글자에서_상품명을_찾는다(text: String, expected: String?) {
        #expect(ProductNameCleaner.name(fromSharedText: text, url: URL(string: "https://example.com/1")!) == expected)
    }
}
