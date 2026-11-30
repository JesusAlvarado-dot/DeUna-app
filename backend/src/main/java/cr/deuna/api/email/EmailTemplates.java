package cr.deuna.api.email;

import cr.deuna.api.email.EmailSender.EmailMessage;
import org.springframework.web.util.HtmlUtils;

/** Plantillas de correo en español con la marca DEUNA (HTML simple y versión de texto). */
public final class EmailTemplates {

  private EmailTemplates() {}

  /**
   * Arma un correo con título, párrafos y un botón. Todo texto variable se escapa: los nombres
   * de clientes o negocios nunca se interpretan como HTML.
   */
  public static EmailMessage build(
      String to,
      String toName,
      String subject,
      String title,
      String buttonLabel,
      String buttonUrl,
      String... paragraphs) {
    var html = new StringBuilder();
    html.append(
        """
        <!doctype html><html lang="es"><body style="margin:0;background:#FAF7F2;\
        font-family:Arial,Helvetica,sans-serif;color:#16171B">
        <table role="presentation" width="100%" cellpadding="0" cellspacing="0"><tr><td align="center" \
        style="padding:32px 16px"><table role="presentation" width="100%" style="max-width:520px;\
        background:#ffffff;border-radius:16px;border:1px solid #E7E1D8"><tr><td style="padding:32px">
        <div style="font-size:26px;font-weight:800;letter-spacing:-1px">deuna<span style="color:#FF5A36">.\
        </span></div>
        """);
    html.append("<h1 style=\"font-size:22px;margin:24px 0 12px\">")
        .append(HtmlUtils.htmlEscape(title))
        .append("</h1>");
    var text = new StringBuilder(title).append("\n\n");
    for (String p : paragraphs) {
      html.append("<p style=\"font-size:15px;line-height:1.5;margin:0 0 12px\">")
          .append(HtmlUtils.htmlEscape(p))
          .append("</p>");
      text.append(p).append("\n\n");
    }
    if (buttonLabel != null && buttonUrl != null) {
      html.append("<p style=\"margin:24px 0\"><a href=\"")
          .append(HtmlUtils.htmlEscape(buttonUrl))
          .append(
              "\" style=\"background:#D2361A;color:#ffffff;text-decoration:none;font-weight:700;"
                  + "padding:14px 22px;border-radius:12px;display:inline-block\">")
          .append(HtmlUtils.htmlEscape(buttonLabel))
          .append("</a></p>");
      text.append(buttonLabel).append(": ").append(buttonUrl).append("\n\n");
    }
    html.append(
        """
        <p style="font-size:12px;color:#5F5B55;margin-top:24px">Recibís este correo por tu cuenta en \
        DEUNA. Si no fuiste vos, podés ignorarlo.</p></td></tr></table></td></tr></table></body></html>
        """);
    text.append("— DEUNA");
    return new EmailMessage(to, toName, subject, html.toString(), text.toString());
  }
}
