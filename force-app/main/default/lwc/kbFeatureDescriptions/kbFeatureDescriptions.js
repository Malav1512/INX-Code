import { LightningElement, api, track } from 'lwc';
import { resolveFeatureIconUrl } from 'c/featureIcons';

export default class KbFeatureDescriptions extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    @track searchTerm = '';
    @track searchKey = '';
    @track expandedSections = {};

    // Sub-documents view states
    @track isDetailsView = false;
    @track selectedArticleTitle = '';
    @track selectedArticleSubtitle = '';
    @track detailDocs = [];

    delayTimeout;

    get displayTitle() {
        return this.paneTitle || 'Feature Descriptions';
    }

    get displayDescription() {
        return this.paneDescription !== undefined ? this.paneDescription : "Rather than one large user manual, Invixium has created Feature Description Documents (FDDs) on individual hardware and software features. They are broken down into specific functions, so it is easy for you to find what you are looking for. If there are any additional features you require a FDD for, contact Invixium's Technical Services team, support@invixium.com.";
    }

    get isDefaultDescription() {
        return !this.paneDescription;
    }

    get filteredFddList() {
        const query = this.searchKey.toLowerCase();
        
        // Group articles by category lookup Id
        const articlesByCategory = {};
        this.articles.forEach(art => {
            // Search filter
            const matchesQuery = !query || 
                (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                (art.Content__c && art.Content__c.toLowerCase().includes(query)) ||
                (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

            if (!matchesQuery) return;

            const catId = art.Category__c || 'unassigned';
            if (!articlesByCategory[catId]) {
                articlesByCategory[catId] = [];
            }
            
            // Format date helper
            let formattedDate = '';
            if (art.Release_Date__c) {
                formattedDate = art.Release_Date__c;
            } else if (art.LastModifiedDate) {
                formattedDate = new Date(art.LastModifiedDate).toLocaleDateString('en-US', {
                    year: 'numeric',
                    month: 'short',
                    day: 'numeric'
                });
            }

            const titleStr = art.Title__c || '';
            const iconUrl = resolveFeatureIconUrl(art);

            articlesByCategory[catId].push({
                id: art.Id,
                title: titleStr,
                desc: art.Subtitle__c || art.Summary__c || '',
                size: art.File_Size__c || 'N/A',
                date: formattedDate,
                fileUrl: art.File_URL__c || art.External_Link__c || '#',
                iconUrl: iconUrl
            });
        });

        // Map category records to FDD sections
        const sections = this.categories.map(cat => {
            const docs = articlesByCategory[cat.Id] || [];
            
            // Auto expand the first few sections if not explicitly toggled
            if (this.expandedSections[cat.Id] === undefined) {
                this.expandedSections[cat.Id] = true; // default expand
            }

            const isOpen = this.expandedSections[cat.Id];

            return {
                id: cat.Id,
                category: cat.Name,
                docs: docs,
                hasDocs: docs.length > 0,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
            };
        });

        // Include unassigned articles if any exist
        if (articlesByCategory['unassigned']) {
            const docs = articlesByCategory['unassigned'];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const isOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'General Feature Descriptions',
                docs: docs,
                hasDocs: true,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
            });
        }

        return sections.filter(sec => sec.hasDocs);
    }

    get hasFdd() {
        return this.filteredFddList.length > 0;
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

    handleCardClick(event) {
        const artId = event.currentTarget.dataset.id;
        const art = this.articles.find(a => a.Id === artId);
        if (art) {
            this.selectedArticleTitle = art.Title__c;
            this.selectedArticleSubtitle = art.Subtitle__c || '';
            const docs = [];
            
            if (art.Additional_Files__c) {
                try {
                    const parsed = JSON.parse(art.Additional_Files__c);
                    parsed.forEach(doc => {
                        docs.push({
                            id: doc.id || doc.title,
                            title: doc.title,
                            url: doc.url,
                            date: doc.date
                        });
                    });
                } catch (e) {
                    console.error('Error parsing Additional_Files__c:', e);
                }
            }
            
            // Fallback for backwards compatibility if no additional files are added but main file is populated
            if (docs.length === 0 && art.File_URL__c) {
                let formattedDate = '';
                if (art.Release_Date__c) {
                    formattedDate = art.Release_Date__c;
                } else if (art.LastModifiedDate) {
                    formattedDate = art.LastModifiedDate;
                }
                docs.push({
                    id: 'main-file',
                    title: art.Title__c + ' Documentation',
                    url: art.File_URL__c,
                    date: formattedDate
                });
            }

            this.detailDocs = docs;
            this.isDetailsView = true;
        }
    }

    handleBack() {
        this.isDetailsView = false;
        this.selectedArticleTitle = '';
        this.selectedArticleSubtitle = '';
        this.detailDocs = [];
    }
}
