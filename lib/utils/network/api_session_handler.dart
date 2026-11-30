import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../model/base_model.dart';
import '../../my_widget/review_approved_dialog.dart';
import '../../routes/app_routes.dart';
import '../bx_loading.dart';
import 'api_code.dart';
import 'get_store.dart';

/// 全局业务码副作用：Toast + 清 session + 路由跳转。
abstract final class ApiSessionHandler {
  /// 统一跳转登录：先关 Loading，避免 token 过期后遮罩残留。
  static void goLogin({bool clearStack = true}) {
    BXLoading.reset();
    if (Get.currentRoute == AppRoutes.login) return;
    if (clearStack) {
      Get.offAllNamed(AppRoutes.login);
    } else {
      Get.offAndToNamed(AppRoutes.login);
    }
  }

  /// 直接使用 DioManager 的调用方在拿到响应体后调用：命中全局码
  /// （未登录/token 失效、无权限、订阅到期）时走统一处理，返回 true 表示已处理。
  static bool handleGlobalBody(dynamic body, {bool showError = true}) {
    if (body is! Map) return false;
    final code = int.tryParse(body['code'].toString());
    if (code == null || !ApiCodePolicy.isGlobal(code)) return false;
    handleGlobal(code, body['msg']?.toString() ?? '', showError: showError);
    return true;
  }

  static void handleGlobal(int code, String msg, {required bool showError, bool isAuthApi = false}) {
    switch (code) {
      case ApiCode.jsqExpired:
        _onJsqExpired(msg, showError, isAuthApi: isAuthApi);
      case ApiCode.unauthorized:
        _onUnauthorized(msg, showError);
      case ApiCode.forbidden:
        _onForbidden(msg);
      default:
        break;
    }
  }

  static void _onUnauthorized(String msg, bool showError) {
    GetStore.getInstance().cleanUser();
    BXLoading.reset();
    if (showError && msg.isNotEmpty) BXLoading.showToast(msg);
    Future.delayed(const Duration(seconds: 1), () => goLogin(clearStack: false));
  }

  static void _onForbidden(String msg) {
    BXLoading.reset();
    if (msg.isNotEmpty) BXLoading.showError(toast: msg);
    Future.delayed(const Duration(milliseconds: 300), () {
      if (Get.currentRoute != AppRoutes.home) {
        Get.offAllNamed(AppRoutes.home);
      }
    });
  }

  static void _onJsqExpired(String msg, bool showError, {bool isAuthApi = false}) {
    if (!isAuthApi) {
      GetStore.getInstance().cleanUser();
    }
    BXLoading.reset();
    if (!showError) {
      if (!isAuthApi) goLogin(clearStack: true);
      return;
    }
    final body = msg.trim().isNotEmpty ? msg.trim() : '服务已到期，请联系管理员';
    if (Get.isDialogOpen ?? false) {
      if (!isAuthApi) goLogin(clearStack: true);
      return;
    }
    Get.dialog<void>(
      ReviewApprovedDialog(
        title: body,
        message: '',
        badgeText: '',
        buttonText: '我知道了',
        useFailureArtwork: true,
        onConfirmed: () {
          Get.back<void>();
          if (!isAuthApi) goLogin(clearStack: true);
        },
      ),
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.50),
    );
  }

  static void handleBusinessFail(
    BaseModel model, {
    required bool showError,
    Function(String, BaseModel)? failed,
    bool autoToast = true,
  }) {
    if (failed != null) failed(model.msg, model);
    if (autoToast &&
        model.code != ApiCode.silent &&
        showError &&
        model.msg.isNotEmpty) {
      BXLoading.showToast(model.msg);
    }
  }
}
