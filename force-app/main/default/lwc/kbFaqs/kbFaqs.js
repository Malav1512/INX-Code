import { LightningElement, api, track } from 'lwc';

export default class KbFaqs extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    get displayTitle() {
        return this.paneTitle || 'FAQs';
    }

    get displayDescription() {
        return this.paneDescription || '';
    }

    @track searchTerm = '';
    @track searchKey = '';
    @track expandedSections = {};

    delayTimeout;

    get filteredFaqsList() {
        const query = this.searchKey.toLowerCase();

        // Group articles by Category
        const faqsByCategory = {};
        this.articles.forEach(art => {
            const matchesQuery = !query || 
                (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                (art.Content__c && art.Content__c.toLowerCase().includes(query)) ||
                (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

            if (!matchesQuery) return;

            const catId = art.Category__c || 'unassigned';
            if (!faqsByCategory[catId]) {
                faqsByCategory[catId] = [];
            }
            faqsByCategory[catId].push({
                id: art.Id,
                question: art.Title__c || 'No Question',
                answer: art.Content__c || art.Summary__c || ''
            });
        });

        // Map to sections
        const sections = this.categories.map(cat => {
            const faqs = faqsByCategory[cat.Id] || [];
            
            if (this.expandedSections[cat.Id] === undefined) {
                this.expandedSections[cat.Id] = true; // Outer category open by default
            }

            const outerOpen = this.expandedSections[cat.Id];

            return {
                id: cat.Id,
                category: cat.Name,
                faqs: faqs.map((faq, idx) => {
                    return {
                        ...faq,
                        serialNumber: idx + 1
                    };
                }),
                hasFaqs: faqs.length > 0,
                isOpen: outerOpen,
                chevronIcon: outerOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: outerOpen ? 'utility:chevronup' : 'utility:chevrondown'
            };
        });

        // Add unassigned if any
        if (faqsByCategory['unassigned']) {
            const faqs = faqsByCategory['unassigned'];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const outerOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'General FAQs',
                faqs: faqs.map((faq, idx) => {
                    return {
                        ...faq,
                        serialNumber: idx + 1
                    };
                }),
                hasFaqs: true,
                isOpen: outerOpen,
                chevronIcon: outerOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: outerOpen ? 'utility:chevronup' : 'utility:chevrondown'
            });
        }

        return sections.filter(sec => sec.hasFaqs);
    }

    get hasFaqs() {
        return this.filteredFaqsList.length > 0;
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
