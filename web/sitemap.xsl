<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0"
  xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:sitemap="http://www.sitemaps.org/schemas/sitemap/0.9"
  xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">

  <xsl:output method="html" version="1.0" encoding="UTF-8" indent="yes"/>

  <xsl:template match="/">
    <html lang="en">
      <head>
        <meta charset="UTF-8"/>
        <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
        <title>XML Sitemap — Haujzo Freight Logistics</title>
        <style>
          :root {
            --navy: #122F51;
            --navy-light: #1B4374;
            --orange: #FF6200;
            --bg: #F8FAFC;
            --card: #FFFFFF;
            --text: #0F172A;
            --muted: #475569;
            --border: #E2E8F0;
          }
          * { box-sizing: border-box; }
          body {
            margin: 0;
            padding: 32px 20px;
            font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
            background: var(--bg);
            color: var(--text);
            line-height: 1.5;
          }
          .container {
            max-width: 980px;
            margin: 0 auto;
          }
          .header {
            background: linear-gradient(135deg, var(--navy) 0%, var(--navy-light) 100%);
            color: #FFFFFF;
            padding: 28px 32px;
            border-radius: 14px;
            margin-bottom: 24px;
            box-shadow: 0 10px 28px rgba(18, 47, 81, 0.14);
          }
          .header h1 {
            margin: 0 0 8px 0;
            font-size: 24px;
            font-weight: 700;
            letter-spacing: -0.2px;
          }
          .header p {
            margin: 0;
            font-size: 14px;
            color: rgba(255, 255, 255, 0.85);
          }
          .badge {
            display: inline-block;
            margin-top: 14px;
            padding: 4px 12px;
            border-radius: 999px;
            background: var(--orange);
            color: #FFFFFF;
            font-size: 12px;
            font-weight: 600;
          }
          .card {
            background: var(--card);
            border: 1px solid var(--border);
            border-radius: 12px;
            overflow: hidden;
            box-shadow: 0 2px 10px rgba(15, 23, 42, 0.04);
          }
          table {
            width: 100%;
            border-collapse: collapse;
            font-size: 14px;
          }
          thead th {
            text-align: left;
            padding: 14px 18px;
            background: #F1F5F9;
            color: var(--navy);
            font-size: 12px;
            font-weight: 700;
            text-transform: uppercase;
            letter-spacing: 0.5px;
            border-bottom: 1px solid var(--border);
          }
          tbody td {
            padding: 13px 18px;
            border-bottom: 1px solid var(--border);
            color: var(--muted);
            vertical-align: middle;
          }
          tbody tr:last-child td {
            border-bottom: none;
          }
          tbody tr:hover {
            background: #F8FAFC;
          }
          a {
            color: var(--navy);
            font-weight: 600;
            text-decoration: none;
            word-break: break-all;
          }
          a:hover {
            color: var(--orange);
            text-decoration: underline;
          }
          .pill {
            display: inline-block;
            padding: 2px 8px;
            border-radius: 6px;
            background: #EFF6FF;
            color: var(--navy);
            font-size: 12px;
            font-weight: 600;
          }
          .footer {
            margin-top: 18px;
            font-size: 12px;
            color: var(--muted);
            text-align: center;
          }
          @media (max-width: 640px) {
            thead th:nth-child(3), tbody td:nth-child(3),
            thead th:nth-child(4), tbody td:nth-child(4) {
              display: none;
            }
          }
        </style>
      </head>
      <body>
        <div class="container">
          <div class="header">
            <h1>Haujzo XML Sitemap</h1>
            <p>Canonical indexable URLs for search engines (Google Search Console, Bing Webmaster Tools).</p>
            <span class="badge">
              <xsl:value-of select="count(sitemap:urlset/sitemap:url)"/> Canonical URLs
            </span>
          </div>
          <div class="card">
            <table>
              <thead>
                <tr>
                  <th>URL</th>
                  <th>Last Modified</th>
                  <th>Change Freq</th>
                  <th>Priority</th>
                  <th>Images</th>
                </tr>
              </thead>
              <tbody>
                <xsl:for-each select="sitemap:urlset/sitemap:url">
                  <tr>
                    <td>
                      <a href="{sitemap:loc}">
                        <xsl:value-of select="sitemap:loc"/>
                      </a>
                    </td>
                    <td><xsl:value-of select="sitemap:lastmod"/></td>
                    <td><xsl:value-of select="sitemap:changefreq"/></td>
                    <td><span class="pill"><xsl:value-of select="sitemap:priority"/></span></td>
                    <td><xsl:value-of select="count(image:image)"/></td>
                  </tr>
                </xsl:for-each>
              </tbody>
            </table>
          </div>
          <div class="footer">
            Sitemaps.org 0.9 Protocol &#8226; Haujzo Freight Logistics (haujzo.com)
          </div>
        </div>
      </body>
    </html>
  </xsl:template>
</xsl:stylesheet>
