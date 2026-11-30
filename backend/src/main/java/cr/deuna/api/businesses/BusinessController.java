package cr.deuna.api.businesses;

import cr.deuna.api.businesses.BusinessQueryService.BusinessDetail;
import cr.deuna.api.businesses.BusinessQueryService.BusinessSummary;
import cr.deuna.api.businesses.BusinessQueryService.SearchCriteria;
import cr.deuna.api.businesses.BusinessQueryService.Sort;
import cr.deuna.api.reviews.ReviewQueryService;
import cr.deuna.api.reviews.ReviewQueryService.ReviewPage;
import cr.deuna.api.shared.ApiException;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Endpoints públicos de búsqueda y ficha de establecimientos. */
@RestController
@RequestMapping("/api/v1/businesses")
public class BusinessController {

  private final BusinessQueryService queries;
  private final ReviewQueryService reviews;

  public BusinessController(BusinessQueryService queries, ReviewQueryService reviews) {
    this.queries = queries;
    this.reviews = reviews;
  }

  /**
   * Busca establecimientos. Con {@code lat}/{@code lng} filtra por radio y ordena por distancia.
   *
   * @param sort distance | rating | price
   */
  @GetMapping
  public List<BusinessSummary> search(
      @RequestParam(required = false) Double lat,
      @RequestParam(required = false) Double lng,
      @RequestParam(required = false) Integer radiusKm,
      @RequestParam(required = false) String q,
      @RequestParam(required = false) String category,
      @RequestParam(required = false) String sort,
      @RequestParam(required = false) Long maxPrice,
      @RequestParam(required = false) Double minRating) {
    if ((lat == null) != (lng == null)) {
      throw ApiException.badRequest("BAD_LOCATION", "Enviá latitud y longitud juntas.");
    }
    if (lat != null && (Math.abs(lat) > 90 || Math.abs(lng) > 180)) {
      throw ApiException.badRequest("BAD_LOCATION", "Coordenadas fuera de rango.");
    }
    return queries.search(
        new SearchCriteria(
            lat, lng, radiusKm, q, category, parseSort(sort), maxPrice, minRating, null));
  }

  @GetMapping("/{id}")
  public BusinessDetail detail(@PathVariable UUID id) {
    return queries.detail(id);
  }

  @GetMapping("/{id}/reviews")
  public ReviewPage reviews(
      @PathVariable UUID id,
      @RequestParam(defaultValue = "0") int page,
      @RequestParam(defaultValue = "20") int size) {
    queries.detail(id); // 404 si no existe o no es visible
    return reviews.page(id, page, size);
  }

  private static Sort parseSort(String sort) {
    if (sort == null || sort.isBlank()) {
      return null;
    }
    try {
      return Sort.valueOf(sort.trim().toUpperCase(Locale.ROOT));
    } catch (IllegalArgumentException e) {
      throw ApiException.badRequest("BAD_SORT", "Orden no válido: usá distance, rating o price.");
    }
  }
}
