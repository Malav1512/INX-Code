import { LightningElement, api, track } from 'lwc';

export default class KbPolicies extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    get displayTitle() {
        return this.paneTitle || 'Policies';
    }

    get displayDescription() {
        return this.paneDescription !== undefined ? this.paneDescription : 'Access official policy documents, warranties, compliance certificates, and privacy statements.';
    }

    @track searchTerm = '';
    @track searchKey = '';
    @track expandedSections = {};

    delayTimeout;

    get filteredPoliciesList() {
        const query = this.searchKey.toLowerCase();

        const policies = this.articles.map(art => {
            const matchesQuery = !query || 
                (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                (art.Content__c && art.Content__c.toLowerCase().includes(query)) ||
                (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

            if (!matchesQuery) return null;

            if (this.expandedSections[art.Id] === undefined) {
                this.expandedSections[art.Id] = false; // default collapsed for policies
            }

            const isOpen = this.expandedSections[art.Id];

            let catName = 'Untitled Policy';
            if (art.Category__c) {
                const cat = this.categories.find(c => c.Id === art.Category__c);
                if (cat) {
                    catName = cat.Name;
                }
            }
            if (catName === 'Untitled Policy' && art.Title__c) {
                catName = art.Title__c;
            }

            return {
                id: art.Id,
                title: catName,
                content: art.Content__c || art.Summary__c || '',
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright'
            };
        }).filter(pol => pol !== null);

        return policies;
    }

    get hasPolicies() {
        return this.filteredPoliciesList.length > 0;
    }

    toggleSection(event) {
        const sectionId = event.currentTarget.dataset.section;
        this.expandedSections = {
            ...this.expandedSections,
            [sectionId]: !this.expandedSections[sectionId]
        };
    }

    handleSearchKeyChange(event) {
        this.searchTerm = event.target.value;
        window.clearTimeout(this.delayTimeout);
        this.delayTimeout = setTimeout(() => {
            this.searchKey = this.searchTerm;
        }, 300);
    }
}