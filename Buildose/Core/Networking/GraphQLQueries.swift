import Foundation

enum GraphQLQueries {
    static let getCatalogFilters = """
    query GetCatalogFilters {
      categories {
        id
        name
        slug
        imageUrl
        childCategories {
          id
          name
          slug
          imageUrl
        }
      }
      brands {
        id
        name
        slug
        description
        status
        coverImageUrl
        logoUrl
      }
      dealers {
        id
        name
        city
        state
        status
        brands {
          id
          name
        }
      }
    }
    """

    static let getProducts = """
    query GetProducts($categoryId: ID, $brandId: ID, $search: String, $first: Int = 30, $after: String) {
      products(categoryId: $categoryId, brandId: $brandId, search: $search, first: $first, after: $after) {
        pageInfo {
          hasNextPage
          endCursor
        }
        nodes {
          id
          name
          slug
          description
          shortDescription
          tagline
          isAvailable
          isFavorited
          brand { id name }
          categories { id name slug }
          images { id name thumbnailUrl aspectRatio }
          specifications {
            id value unit
            specAttribute { id name label key }
          }
          skus {
            id skuCode unitOfMeasure basePrice effectivePrice currency available swatchColorHex
          }
        }
      }
    }
    """

    static let getProductsSearch = """
    query GetProductsSearch(
      $categoryId: ID
      $brandId: ID
      $search: String
      $featured: Boolean
      $colorFamily: String
      $swatchColors: [String!]
      $sortBy: ProductSortEnum = RELEVANCE
      $specFilters: [SpecFilterInput!]
      $first: Int = 30
      $after: String
    ) {
      productsSearch(
        categoryId: $categoryId
        brandId: $brandId
        search: $search
        featured: $featured
        colorFamily: $colorFamily
        swatchColors: $swatchColors
        includeSubcategories: true
        sortBy: $sortBy
        specFilters: $specFilters
        first: $first
        after: $after
      ) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id name slug description shortDescription tagline isAvailable isFavorited
          brand { id name }
          categories { id name slug }
          images { id name thumbnailUrl aspectRatio }
          specifications {
            id value unit
            specAttribute { id name label key }
          }
          skus {
            id skuCode unitOfMeasure basePrice effectivePrice currency available swatchColorHex
          }
        }
      }
    }
    """

    static let getCatalogFacets = """
    query GetCatalogFacets($categoryId: ID, $brandId: ID, $search: String) {
      catalogFacets(categoryId: $categoryId, brandId: $brandId, search: $search) {
        id key name label unit isFilterable dataType values
      }
    }
    """

    static let getBrandDetail = """
    query GetBrandDetail($id: ID!, $first: Int = 30, $after: String) {
      brand(id: $id) {
        id name slug description status logoUrl coverImageUrl website
        dealers { id name city state status }
        products(first: $first, after: $after) {
          pageInfo { hasNextPage endCursor }
          nodes {
            id name slug description shortDescription tagline isAvailable isFavorited
            brand { id name }
            categories { id name slug }
            images { id name thumbnailUrl aspectRatio }
            specifications {
              id value unit
              specAttribute { id name label key }
            }
            skus {
              id skuCode unitOfMeasure basePrice effectivePrice currency available swatchColorHex
            }
          }
        }
      }
    }
    """

    static let getProductsByIds = """
    query GetProductsByIds($ids: [ID!]!, $first: Int = 100) {
      productsByIds(ids: $ids, first: $first) {
        nodes {
          id name slug description shortDescription tagline isAvailable isFavorited
          brand { id name }
          categories { id name slug }
          images { id name thumbnailUrl aspectRatio }
          specifications {
            id value unit
            specAttribute { id name label key }
          }
          skus {
            id skuCode unitOfMeasure basePrice effectivePrice currency available swatchColorHex
          }
        }
      }
    }
    """

    static let getFavoriteProducts = """
    query GetFavoriteProducts($first: Int = 100) {
      favoriteProducts(first: $first) {
        nodes { id }
      }
    }
    """

    static let getForYou = """
    query GetForYou($first: Int = 20, $after: String) {
      forYou(first: $first, after: $after) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id name slug description shortDescription tagline isAvailable isFavorited
          brand { id name }
          categories { id name slug }
          images { id name thumbnailUrl aspectRatio }
          specifications {
            id value unit
            specAttribute { id name label key }
          }
          skus {
            id skuCode unitOfMeasure basePrice effectivePrice currency available swatchColorHex
          }
        }
      }
    }
    """

    static let getProductDetail = """
    query GetProductDetail($id: ID!) {
      product(id: $id) {
        id name slug description shortDescription tagline isAvailable isFavorited
        brand {
          id name
          dealers { id name city state }
        }
        categories { id name slug }
        images { id name url thumbnailUrl aspectRatio }
        documents { id name contentType byteSize url thumbnailUrl }
        specifications {
          id value unit
          specAttribute { id name label key }
        }
        skus {
          id skuCode unitOfMeasure basePrice effectivePrice salePrice currency available swatchColorHex specOverrides
          images { id name url thumbnailUrl }
          variants {
            id displayName displayValue variantType variantValue specValue
            specAttribute { id name label key }
          }
        }
      }
    }
    """

    static let getRelatedProducts = """
    query GetRelatedProducts($productId: ID!, $mode: RelatedProductModeEnum = SIMILAR, $first: Int = 12) {
      relatedProducts(productId: $productId, mode: $mode, first: $first) {
        nodes {
          id name slug shortDescription tagline isAvailable isFavorited
          brand { id name }
          categories { id name slug }
          images { id name thumbnailUrl aspectRatio }
          skus { id skuCode unitOfMeasure basePrice effectivePrice currency available swatchColorHex }
        }
      }
    }
    """

    static let getIdeaBoards = """
    query GetIdeaBoards($projectId: ID) {
      ideaBoards(projectId: $projectId) {
        id name description projectId itemCount coverImageUrl
        products { id }
      }
    }
    """

    static let getIdeaBoard = """
    query GetIdeaBoard($id: ID!) {
      ideaBoard(id: $id) {
        id name description projectId itemCount coverImageUrl
        products { id }
      }
    }
    """

    static let createIdeaBoard = """
    mutation CreateIdeaBoard($input: CreateIdeaBoardInput!) {
      createIdeaBoard(input: $input) {
        ideaBoard { id name description projectId coverImageUrl products { id } }
        success errors
      }
    }
    """

    static let renameIdeaBoard = """
    mutation RenameIdeaBoard($input: RenameIdeaBoardInput!) {
      renameIdeaBoard(input: $input) {
        ideaBoard { id name description projectId coverImageUrl products { id } }
        success errors
      }
    }
    """

    static let deleteIdeaBoard = """
    mutation DeleteIdeaBoard($input: DeleteIdeaBoardInput!) {
      deleteIdeaBoard(input: $input) {
        success errors
      }
    }
    """

    static let addProductToBoard = """
    mutation AddProductToBoard($input: AddProductToBoardInput!) {
      addProductToBoard(input: $input) {
        ideaBoard { id name description projectId coverImageUrl products { id } }
        success errors
      }
    }
    """

    static let removeProductFromBoard = """
    mutation RemoveProductFromBoard($input: RemoveProductFromBoardInput!) {
      removeProductFromBoard(input: $input) {
        ideaBoard { id name description projectId coverImageUrl products { id } }
        success errors
      }
    }
    """

    static let toggleFavoriteProduct = """
    mutation ToggleFavoriteProduct($input: ToggleFavoriteProductInput!) {
      toggleFavoriteProduct(input: $input) {
        favorited
        errors
        success
      }
    }
    """

    static let addProjectSku = """
    mutation AddProjectSku($input: AddProjectSkuInput!) {
      addProjectSku(input: $input) {
        projectSku { id status quantity }
        errors
        success
      }
    }
    """

    static let removeProjectSku = """
    mutation RemoveProjectSku($input: RemoveProjectSkuInput!) {
      removeProjectSku(input: $input) {
        success
        errors
      }
    }
    """

    static let createProjectSpace = """
    mutation CreateProjectSpace($input: CreateProjectSpaceInput!) {
      createProjectSpace(input: $input) {
        projectSpace {
          id name slug description floor area unit coverImageUrl
          documents { id name contentType byteSize url thumbnailUrl }
        }
        success
        errors
      }
    }
    """

    static let getProjects = """
    query GetProjects($status: String) {
      projects(status: $status) {
        id name description status projectType coverImageUrl checkoutTotal createdAt updatedAt
        organization { id name slug }
        projectAddresses { id line1 city state postalCode }
        projectSpaces { id }
        projectSkus {
          id quantity
          productSku {
            id basePrice
            product { id images { id thumbnailUrl } }
          }
        }
        rfqs { id status }
      }
    }
    """

    static let getProjectDetail = """
    query GetProjectDetail($id: ID!) {
      project(id: $id) {
        id name description status projectType coverImageUrl checkoutTotal
        organization { id name slug }
        projectAddresses { id name line1 city state postalCode isDefault }
        projectSpaces {
          id name slug description floor area unit coverImageUrl
          documents { id name contentType byteSize url thumbnailUrl }
        }
        projectSkus {
          id quantity status note estimatedUnitCost
          projectSpace { id name }
          productSku {
            id skuCode unitOfMeasure basePrice
            product {
              id name
              images { id thumbnailUrl }
              brand { id name }
            }
          }
        }
        rfqs {
          id message status requiredBy
          rfqLines { id }
          quoteRequests {
            id status
            quoteResponse {
              id freightAmount status
              quoteResponseLines { id unitPrice uom rfqLine { id quantity } }
            }
          }
        }
        orders {
          id orderNumber status paymentStatus paymentMethod total createdAt
          shippingAddress { city state }
          orderItems { id }
          orderFulfillments { id status vehicleType expectedDeliveryDate dealer { id name } }
        }
      }
    }
    """

    static let updateProjectSku = """
    mutation UpdateProjectSku($input: UpdateProjectSkuInput!) {
      updateProjectSku(input: $input) {
        projectSku { id quantity status note }
        errors
        success
      }
    }
    """

    static let getRfqs = """
    query GetRfqs($projectId: ID!, $status: String) {
      rfqs(projectId: $projectId, status: $status) {
        id message status requiredBy revisionNumber
        project { id name }
        rfqLines {
          id quantity note
          productSku {
            id skuCode unitOfMeasure
            product { id name images { id thumbnailUrl } }
          }
        }
        quoteRequests {
          id status
          dealer { id name city }
          quoteResponse {
            id status freightAmount freightType payoutTerms validUntil
            quoteResponseLines {
              id unitPrice uom deliveryTerms deliveryDays
              rfqLine { id quantity }
            }
          }
        }
        award {
          id
          awardLines { id dealer { id name } }
        }
      }
    }
    """

    static let getRfqDetail = """
    query GetRfqDetail($id: ID!) {
      rfq(id: $id) {
        id message status requiredBy revisionNumber
        project { id name }
        rfqLines {
          id quantity note
          productSku {
            id skuCode unitOfMeasure
            product { id name images { id thumbnailUrl } }
          }
        }
        quoteRequests {
          id status
          dealer { id name city }
          quoteResponse {
            id status freightAmount freightType payoutTerms validUntil terms
            quoteResponseLines {
              id unitPrice uom deliveryTerms deliveryDays
              rfqLine { id quantity }
            }
          }
        }
        award {
          id
          awardLines { id dealer { id name } }
        }
      }
    }
    """

    static let createRfq = """
    mutation CreateRfq($input: CreateRfqInput!) {
      createRfq(input: $input) {
        rfq { id status }
        errors
        success
      }
    }
    """

    static let getOrders = """
    query GetOrders($projectId: ID!, $status: String) {
      orders(projectId: $projectId, status: $status) {
        id orderNumber trackingNumber status paymentStatus paymentMethod total createdAt
        project { id name }
        shippingAddress { city state }
        orderItems {
          id
          productSku { id product { id images { id thumbnailUrl } } }
        }
        orderFulfillments {
          id status vehicleType expectedDeliveryDate courierName consignmentNumber
          dealer { id name }
        }
      }
    }
    """

    static let getOrderDetail = """
    query GetOrderDetail($id: ID!) {
      order(id: $id) {
        id orderNumber trackingNumber status paymentStatus paymentMethod paymentTerms total createdAt clientApprovedAt
        project { id name }
        shippingAddress { name phone line1 city state postalCode }
        orderItems {
          id quantity unitPrice lineTotal
          productSku { id skuCode unitOfMeasure product { id name } }
        }
        orderFulfillments {
          id status vehicleType expectedDeliveryDate courierName consignmentNumber trackingNumber dispatchNote
          dealer { id name }
        }
      }
    }
    """

    static let approveOrder = """
    mutation ApproveOrder($input: ApproveOrderInput!) {
      approveOrder(input: $input) {
        order { id status }
        errors
        success
      }
    }
    """

    static let cancelOrder = """
    mutation CancelOrder($input: CancelOrderInput!) {
      cancelOrder(input: $input) {
        order { id status }
        errors
        success
      }
    }
    """

    static let getMe = """
    query GetMe {
      me {
        id emailAddress fullName phoneNumber roles verifiedBuilder
        builderProfile { companyName profession verificationStatus }
        clientProfile { fullName phoneNumber }
        workingDealer { id name city state }
        workingBrand { id name }
      }
    }
    """

    static let getHomeDiscovery = """
    query GetHomeDiscovery {
      styleCollections(limit: 12) {
        id name description coverImageUrl
        brand { id name }
      }
      topics(limit: 12) {
        id title slug axis coverImageUrl
      }
      brandVideos(limit: 12) {
        id title videoType youtubeUrl
        brand { id name }
      }
      upcomingEvents(limit: 6) {
        id title slug description location eventUrl coverImageUrl startsAt
      }
      activeCompetitions(limit: 6) {
        id title slug description kind prize entryUrl coverImageUrl submissionsCloseAt
      }
    }
    """
}
