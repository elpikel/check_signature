defmodule CheckSignatureWeb.PageControllerTest do
  use CheckSignatureWeb.ConnCase, async: true

  @slug "jak-sprawdzic-wyrok-po-sygnaturze"

  @firm_slugs ~w(
    jak-czytac-wyrok-sentencja-i-uzasadnienie
    wniosek-o-uzasadnienie-wyroku-i-termin-na-apelacje
    sprzeciw-od-nakazu-zaplaty-termin-i-co-napisac
    prawomocnosc-wyroku-i-klauzula-wykonalnosci
    czy-wyrok-innego-sadu-jest-wiazacy
  )

  defp document(conn, path),
    do: conn |> get(path) |> html_response(200) |> LazyHTML.from_document()

  defp attr(document, selector, name),
    do: document |> LazyHTML.query(selector) |> LazyHTML.attribute(name)

  describe "home/2" do
    test "links to the blog article", %{conn: conn} do
      assert conn |> document(~p"/") |> attr("#footer-article-link", "href") == ["/blog/#{@slug}"]
    end
  end

  describe "llms.txt" do
    test "is served and points at the article", %{conn: conn} do
      assert conn |> get("/llms.txt") |> response(200) =~ "https://orzecze-nie.pl/blog/#{@slug}"
    end
  end

  describe "blog/2" do
    test "lists the article and links to the full post", %{conn: conn} do
      document = document(conn, ~p"/blog")

      assert attr(document, "#posts #post-#{@slug} h2 a", "href") == ["/blog/#{@slug}"]
      assert attr(document, ~s(link[rel="canonical"]), "href") == ["https://orzecze-nie.pl/blog"]
    end

    test "is linked from the landing page and from the article", %{conn: conn} do
      assert conn |> document(~p"/") |> attr("#nav-blog-link", "href") == ["/blog"]
      assert conn |> document(~p"/blog/#{@slug}") |> attr("#crumb-blog-link", "href") == ["/blog"]
    end
  end

  describe "article/2" do
    test "serves the article with its SEO head", %{conn: conn} do
      document = document(conn, ~p"/blog/#{@slug}")

      assert attr(document, ~s(link[rel="canonical"]), "href") == [
               "https://orzecze-nie.pl/blog/#{@slug}"
             ]

      assert attr(document, ~s(meta[property="og:type"]), "content") == ["article"]
      assert [description] = attr(document, ~s(meta[name="description"]), "content")
      assert String.length(description) <= 160
      assert document |> LazyHTML.query("h1") |> Enum.count() == 1
    end

    test "structured data is valid JSON describing the article", %{conn: conn} do
      [json] =
        conn
        |> document(~p"/blog/#{@slug}")
        |> LazyHTML.query(~s(script[type="application/ld+json"]))
        |> Enum.map(&LazyHTML.text/1)

      types = json |> JSON.decode!() |> Map.fetch!("@graph") |> Enum.map(& &1["@type"])

      assert types == ["Article", "BreadcrumbList", "FAQPage"]
    end

    test "links back to the author's firm and to the checker", %{conn: conn} do
      document = document(conn, ~p"/blog/#{@slug}")

      assert attr(document, "#author-link", "href") == [
               "https://kkadwokat.pl/zespol/milena-kraluk"
             ]

      assert attr(document, "#firm-contact-link", "href") == ["https://kkadwokat.pl/#kontakt"]

      assert attr(document, "#firm-ai-link", "href") == [
               "https://kkadwokat.pl/uslugi/nowe-technologie"
             ]

      assert attr(document, "#tool-cta a", "href") == ["/#sprawdz"]
    end

    test "every firm article is complete, listed and links to the firm's services", %{conn: conn} do
      index = document(conn, ~p"/blog")
      sitemap = conn |> get("/sitemap.xml") |> response(200)
      llms = conn |> get("/llms.txt") |> response(200)

      for slug <- @firm_slugs do
        url = "https://orzecze-nie.pl/blog/#{slug}"
        document = document(conn, ~p"/blog/#{slug}")

        assert attr(document, ~s(link[rel="canonical"]), "href") == [url]
        assert [description] = attr(document, ~s(meta[name="description"]), "content")
        assert String.length(description) <= 160, slug
        assert document |> LazyHTML.query("h1") |> Enum.count() == 1

        [json] =
          document
          |> LazyHTML.query(~s(script[type="application/ld+json"]))
          |> Enum.map(&LazyHTML.text/1)

        types = json |> JSON.decode!() |> Map.fetch!("@graph") |> Enum.map(& &1["@type"])
        assert types == ["Article", "BreadcrumbList", "FAQPage"]

        assert attr(document, "#author-link", "href") == ["https://kkadwokat.pl/"]

        assert ["https://kkadwokat.pl/uslugi/" <> _] =
                 attr(document, "#firm-service-link", "href")

        assert attr(document, ~s(#firm-cta a[href^="tel:"]), "href") == [
                 "tel:+48698359581",
                 "tel:+48793102489"
               ]

        for "#" <> id <- attr(document, ".toc a", "href") do
          assert document |> LazyHTML.query(~s([id="#{id}"])) |> Enum.count() == 1,
                 "#{slug}##{id}"
        end

        for "/blog/" <> _ = path <- attr(document, "a", "href") do
          assert conn |> get(path) |> html_response(200), "#{slug} -> #{path}"
        end

        assert attr(index, "#posts #post-#{slug} h2 a", "href") == ["/blog/#{slug}"]
        assert sitemap =~ "<loc>#{url}</loc>"
        assert llms =~ url
      end
    end

    test "returns 404 for an unknown article", %{conn: conn} do
      assert conn |> get(~p"/blog/nie-ma-takiego-artykulu") |> html_response(404)
    end
  end
end
