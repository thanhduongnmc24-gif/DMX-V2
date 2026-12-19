import UIKit
import UserNotifications

@main final class UyQuyenUngDung: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    var cuaSo: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        let w = UIWindow(frame: UIScreen.main.bounds)
        cuaSo = w
        apDungPhongCachCuaSo(w)
        w.rootViewController = DichVuDongBo.dungChung.daDangNhap
            ? UINavigationController(rootViewController: ManHinhChinh())
            : ManHinhDangNhap()
        w.makeKeyAndVisible()
        return true
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if #available(iOS 14.0, *) {
            completionHandler([.banner, .sound, .list])
        } else {
            completionHandler([.alert, .sound])
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let id = response.notification.request.identifier
        if id.hasPrefix("dmx.banTinSang.") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                NotificationCenter.default.post(name: .moBanTinSangDMX, object: nil)
            }
        } else if id.hasPrefix("dmx.baoCaoAI.") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                NotificationCenter.default.post(name: .moBaoCaoThuKyAIDMX, object: nil)
            }
        }
        completionHandler()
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
