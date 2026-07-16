public class CustomizationGroupingController {

    private Id quoteIdVar;
    private Boolean isRatesViewVar = false; // DEFAULT here, not in VF

    public Id internalQuoteId {
        get { return quoteIdVar; }
        set {
            quoteIdVar = value;
            loadData(); // may fire before isRatesView is set
        }
    }

    public Boolean isRatesView {
        get { return isRatesViewVar; }
        set {
            isRatesViewVar = value;
            // Re-run loadData if quoteId is already known
            if (quoteIdVar != null) {
                loadData();
            }
        }
    }

    public List<ProposalGroup> groupedData { get; set; }
    public String currencyCode { get; set; }

    public String currencySymbol {
        get {
            // if (currencyCode == 'INR') return '₹';
            if (currencyCode == 'USD' || currencyCode == 'CAD' || currencyCode == 'INR') return '$';
            // if (currencyCode == 'CAD') return '$';
            return currencyCode != null ? currencyCode : '';
        }
    }

    public class ProposalGroup {
        public String proposal { get; set; }
        public List<CustomizationLineItemWrapper> items { get; set; }
        public Decimal total { get; set; }
    }

    public class CustomizationLineItemWrapper {
        public Customization_Line_Item__c cli { get; set; }

        public String descriptionHtml {
            get {
                return TextUtils.toHtml(cli?.Description__c);
            }
        }
    }

    private void loadData() {
        groupedData = new List<ProposalGroup>();

        if (quoteIdVar == null) return;

        Quote q = [
            SELECT CurrencyIsoCode
            FROM Quote
            WHERE Id = :quoteIdVar
            LIMIT 1
        ];
        currencyCode = q.CurrencyIsoCode;

        List<Customization_Line_Item__c> items = [
            SELECT Description__c, Total_Efforts__c, Proposal__c, Rates__c,	Total__c
            FROM Customization_Line_Item__c
            WHERE Quote__c = :quoteIdVar
            ORDER BY Proposal__c, CreatedDate
        ];

        Map<String, ProposalGroup> mapGroup = new Map<String, ProposalGroup>();

        for (Customization_Line_Item__c cli : items) {
            String key = String.valueOf(cli.Proposal__c);

            if (!mapGroup.containsKey(key)) {
                ProposalGroup g = new ProposalGroup();
                g.proposal = key;
                g.items = new List<CustomizationLineItemWrapper>();
                g.total = 0;
                mapGroup.put(key, g);
            }

            ProposalGroup grp = mapGroup.get(key);
            CustomizationLineItemWrapper wrap = new CustomizationLineItemWrapper();
            wrap.cli = cli;
            grp.items.add(wrap);

            // ✅ isRatesViewVar is never null — defaults to false
            if (isRatesViewVar) {
                grp.total += (cli.Total__c != null ? cli.Total__c : 0);
            } else {
                grp.total += (cli.Total_Efforts__c != null ? cli.Total_Efforts__c : 0);
            }
        }

        groupedData = mapGroup.values();
    }
}