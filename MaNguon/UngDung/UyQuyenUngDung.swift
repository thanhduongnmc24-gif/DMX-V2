import UIKit
@main final class UyQuyenUngDung: UIResponder, UIApplicationDelegate {
    var cuaSo: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        cuaSo = w
        apDungPhongCachCuaSo(w)
        w.rootViewController = DichVuDongBo.dungChung.daDangNhap
            ? UINavigationController(rootViewController: ManHinhChinh())
            : ManHinhDangNhap()
        w.makeKeyAndVisible()
        return true
    }

    private func apDungPhongCachCuaSo(_ w: UIWindow) {
        let toiNeon = BangMauBCTD.laToiNeon
        w.overrideUserInterfaceStyle = toiNeon ? .dark : .light
        w.backgroundColor = BangMauBCTD.nenTrang
        w.tintColor = toiNeon ? BangMauBCTD.xanhChuDaoDam : .systemBlue
    }

    func apDungGiaoDien(giuMuc: MucMenuChinh? = nil) {
        guard let w = cuaSo else { return }
        apDungPhongCachCuaSo(w)
        guard let giuMuc else { return }
        UIView.transition(with: w, duration: 0.28, options: [.transitionCrossDissolve]) {
            w.rootViewController = DichVuDongBo.dungChung.daDangNhap
                ? UINavigationController(rootViewController: ManHinhChinh(mucMoDau: giuMuc))
                : ManHinhDangNhap()
        }
    }

    func hienThiManHinhChinh() {
        guard let w = cuaSo else { return }
        apDungPhongCachCuaSo(w)
        UIView.transition(with: w, duration: 0.3, options: .transitionCrossDissolve) {
            w.rootViewController = UINavigationController(rootViewController: ManHinhChinh())
        }
    }

    func hienThiDangNhap() {
        guard let w = cuaSo else { return }
        apDungPhongCachCuaSo(w)
        UIView.transition(with: w, duration: 0.3, options: .transitionCrossDissolve) {
            w.rootViewController = ManHinhDangNhap()
        }
    }
}
