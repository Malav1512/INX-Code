import { LightningElement, api, track } from 'lwc';

const stripHtml = (html) => {
    if (!html) return '';
    return html.replace(/<[^>]+>/g, '')
               .replace(/&nbsp;/g, ' ')
               .replace(/&amp;/g, '&')
               .replace(/&lt;/g, '<')
               .replace(/&gt;/g, '>');
};

export default class KbDownloads extends LightningElement {
    @api categories = [];
    @api articles = [];
    @api paneTitle;
    @api paneDescription;

    get displayTitle() {
        return this.paneTitle || 'Downloads';
    }

    get displayDescription() {
        return this.paneDescription !== undefined ? this.paneDescription : 'Download IXM WEB software, device firmware, and access comprehensive documentation including datasheets, installation guides, marketing materials, and technical resources.';
    }

    @track downloadsSubTab = ''; // Active pill sub-tab
    @track expandedSections = {};
    @track expandedSubSections = {};
    @track searchTerm = '';
    @track searchKey = '';
    @track isWhatsNewModalOpen = false;
    @track whatsNewTitle = '';
    @track whatsNewContent = '';
    @track whatsNewReleasedDate = '';

    delayTimeout;

    // ----- Pill Tabs -----
    get downloadsPills() {
        const parentCategories = this.categories.filter(c => !c.Parent_Category__c);
        
        const preferredOrder = ['IXM WEB', 'Firmware', 'Resources'];
        parentCategories.sort((a, b) => {
            const idxA = preferredOrder.indexOf(a.Name);
            const idxB = preferredOrder.indexOf(b.Name);
            if (idxA !== -1 && idxB !== -1) return idxA - idxB;
            if (idxA !== -1) return -1;
            if (idxB !== -1) return 1;
            return a.Name.localeCompare(b.Name);
        });

        if (parentCategories.length > 0 && !this.downloadsSubTab) {
            this.downloadsSubTab = parentCategories[0].Name;
        }

        return parentCategories.map(cat => {
            const isActive = this.downloadsSubTab === cat.Name;
            return {
                name: cat.Name,
                id: cat.Id,
                active: isActive,
                className: isActive ? 'pill active' : 'pill'
            };
        });
    }

    // ----- Layout mode detection -----
    get isReleasesView() {
        return this.downloadsSubTab === 'IXM WEB';
    }

    get isFirmwareView() {
        return this.downloadsSubTab === 'Firmware';
    }

    get isResourcesView() {
        return this.downloadsSubTab !== 'IXM WEB' && this.downloadsSubTab !== 'Firmware';
    }

    getTopLevelCategoryName(categoryId) {
        const cat = this.categories.find(c => c.Id === categoryId);
        if (!cat) return null;
        if (cat.Parent_Category__c) {
            const parent = this.categories.find(p => p.Id === cat.Parent_Category__c);
            return parent ? parent.Name : cat.Name;
        }
        return cat.Name;
    }

    // ----- Section title / subtitle -----
    get downloadsSectionTitle() {
        if (this.downloadsSubTab === 'IXM WEB') return 'IXM WEB Software Releases';
        if (this.downloadsSubTab === 'Firmware') return 'Device Firmware';
        return this.downloadsSubTab + ' Releases';
    }

    get downloadsSectionSubtitle() {
        if (this.downloadsSubTab === 'IXM WEB') return 'Download the latest versions of IXM WEB software';
        if (this.downloadsSubTab === 'Firmware') return 'Download the latest firmware for your devices';
        return 'Access the latest files for ' + this.downloadsSubTab;
    }

    // ----- RELEASES VIEW (IXM WEB): flat list of release cards -----
    get releaseCards() {
        const cards = [];
        this.articles
            .filter(art => this.getTopLevelCategoryName(art.Category__c) === this.downloadsSubTab)
            .forEach(art => {
                let formattedDate = '';
                if (art.Release_Date__c) {
                    const d = new Date(art.Release_Date__c);
                    formattedDate = d.toLocaleDateString('en-US', {
                        year: 'numeric',
                        month: 'long',
                        day: 'numeric'
                    });
                }

                const cat = this.categories.find(c => c.Id === art.Category__c);
                let categoryTag = '';
                if (cat) {
                    categoryTag = cat.Name;
                }

                cards.push({
                    id: art.Id,
                    title: art.Title__c || 'Untitled',
                    description: art.Subtitle__c || stripHtml(art.Content__c) || '',
                    version: art.Version__c || '',
                    released: formattedDate,
                    size: art.File_Size__c || 'N/A',
                    downloadUrl: art.File_URL__c || art.External_Link__c || '#',
                    downloadLabel: art.Download_Label__c || 'Download',
                    secondaryUrl: art.Secondary_Action_URL__c || '',
                    secondaryLabel: art.Secondary_Action_Label__c || "What's New",
                    hasSecondaryAction: !!art.Secondary_Action_URL__c || !!art.Content__c,
                    whatsNewContent: art.Content__c || '',
                    isLatest: !!art.Featured__c,
                    sortOrder: art.Sort_Order__c || 999,
                    categoryTag: categoryTag
                });
            });

        return cards.sort((a, b) => a.sortOrder - b.sortOrder);
    }

    get hasReleaseCards() {
        return this.releaseCards.length > 0;
    }

    // ----- FIRMWARE VIEW: accordion grouped by device (Category), card grid inside -----
    get filteredFirmwareList() {
        const filesByCategory = {};
        this.articles
            .filter(art => this.getTopLevelCategoryName(art.Category__c) === this.downloadsSubTab)
            .forEach(art => {
                const cat = this.categories.find(c => c.Id === art.Category__c);
                let catId = 'unassigned';
                let categoryTag = '';
                
                if (cat) {
                    catId = cat.Id;
                    categoryTag = cat.Name;
                }

                if (!filesByCategory[catId]) {
                    filesByCategory[catId] = [];
                }

                let formattedDate = '';
                if (art.Release_Date__c) {
                    const d = new Date(art.Release_Date__c);
                    formattedDate = d.toLocaleDateString('en-US', {
                        year: 'numeric',
                        month: 'long',
                        day: 'numeric'
                    });
                }

                // Check for Sub-subcategory
                const isSubSubcategory = !!art.Is_Quick_Link__c;
                const subFiles = [];
                if (isSubSubcategory && art.Additional_Files__c) {
                    try {
                        const parsed = JSON.parse(art.Additional_Files__c);
                        parsed.forEach((sub, idx) => {
                            subFiles.push({
                                id: sub.id || `${art.Id}-sub-${idx}`,
                                title: sub.title || 'Untitled Document',
                                url: sub.url || '#',
                                size: sub.size || ''
                            });
                        });
                    } catch (e) {
                        console.error('Error parsing sub-subcategory firmware:', e);
                    }
                }

                if (isSubSubcategory && this.expandedSubSections[art.Id] === undefined) {
                    this.expandedSubSections[art.Id] = false; // default collapsed
                }
                const subIsOpen = isSubSubcategory ? !!this.expandedSubSections[art.Id] : false;
                const subChevron = subIsOpen ? 'utility:chevronup' : 'utility:chevrondown';

                filesByCategory[catId].push({
                    id: art.Id,
                    isSubSubcategory: isSubSubcategory,
                    title: art.Title__c || 'Untitled File',
                    version: art.Version__c ? 'v' + art.Version__c : art.Title__c || 'Untitled',
                    description: art.Subtitle__c || stripHtml(art.Content__c) || '',
                    date: formattedDate,
                    size: art.File_Size__c || '',
                    downloadUrl: art.File_URL__c || art.External_Link__c || '#',
                    isLatest: !!art.Featured__c,
                    sortOrder: art.Sort_Order__c || 999,
                    categoryTag: categoryTag,
                    // Sub-subcategory fields
                    subFiles: subFiles,
                    subIsOpen: subIsOpen,
                    subChevronIcon: subChevron
                });
            });

        // Sort files within each category
        Object.keys(filesByCategory).forEach(catId => {
            filesByCategory[catId].sort((a, b) => a.sortOrder - b.sortOrder);
        });

        // Map Category list for accordions
        const sections = [];
        this.categories.forEach(cat => {
            if (filesByCategory[cat.Id]) {
                const files = filesByCategory[cat.Id];
                if (this.expandedSections[cat.Id] === undefined) {
                    this.expandedSections[cat.Id] = true;
                }
                const isOpen = this.expandedSections[cat.Id];

                sections.push({
                    id: cat.Id,
                    category: cat.Name,
                    files: files,
                    hasFiles: files.length > 0,
                    isOpen: isOpen,
                    chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                    rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
                });
            }
        });

        // Unassigned
        if (filesByCategory['unassigned']) {
            const files = filesByCategory['unassigned'];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const isOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'Other Firmware',
                files: files,
                hasFiles: true,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
            });
        }

        return sections;
    }

    get hasFirmware() {
        return this.filteredFirmwareList.length > 0;
    }

    // ----- RESOURCES VIEW: accordion with card grid -----
    get filteredResourcesList() {
        const query = this.searchKey.toLowerCase();

        const filesByCategory = {};
        this.articles
            .filter(art => this.getTopLevelCategoryName(art.Category__c) === this.downloadsSubTab)
            .forEach(art => {
                const matchesQuery = !query ||
                    (art.Title__c && art.Title__c.toLowerCase().includes(query)) ||
                    (art.Subtitle__c && art.Subtitle__c.toLowerCase().includes(query)) ||
                    (art.Search_Keywords__c && art.Search_Keywords__c.toLowerCase().includes(query));

                if (!matchesQuery) return;

                const cat = this.categories.find(c => c.Id === art.Category__c);
                let catId = 'unassigned';
                let categoryTag = '';
                
                if (cat) {
                    catId = cat.Id;
                    categoryTag = cat.Name;
                }

                if (!filesByCategory[catId]) {
                    filesByCategory[catId] = [];
                }

                // Check for Sub-subcategory
                const isSubSubcategory = !!art.Is_Quick_Link__c;
                const subFiles = [];
                if (isSubSubcategory && art.Additional_Files__c) {
                    try {
                        const parsed = JSON.parse(art.Additional_Files__c);
                        parsed.forEach((sub, idx) => {
                            subFiles.push({
                                id: sub.id || `${art.Id}-sub-${idx}`,
                                title: sub.title || 'Untitled Document',
                                url: sub.url || '#',
                                size: sub.size || ''
                            });
                        });
                    } catch (e) {
                        console.error('Error parsing sub-subcategory resource:', e);
                    }
                }

                if (isSubSubcategory && this.expandedSubSections[art.Id] === undefined) {
                    this.expandedSubSections[art.Id] = false; // default collapsed
                }
                const subIsOpen = isSubSubcategory ? !!this.expandedSubSections[art.Id] : false;
                const subChevron = subIsOpen ? 'utility:chevronup' : 'utility:chevrondown';

                filesByCategory[catId].push({
                    id: art.Id,
                    isSubSubcategory: isSubSubcategory,
                    title: art.Title__c || 'Untitled File',
                    size: art.File_Size__c || '',
                    downloadUrl: art.File_URL__c || art.External_Link__c || '#',
                    categoryTag: categoryTag,
                    // Sub-subcategory fields
                    subFiles: subFiles,
                    subIsOpen: subIsOpen,
                    subChevronIcon: subChevron
                });
            });

        const sections = [];
        this.categories.forEach(cat => {
            if (filesByCategory[cat.Id]) {
                const files = filesByCategory[cat.Id];
                if (this.expandedSections[cat.Id] === undefined) {
                    this.expandedSections[cat.Id] = true;
                }
                const isOpen = this.expandedSections[cat.Id];

                sections.push({
                    id: cat.Id,
                    category: cat.Name,
                    files: files,
                    hasFiles: files.length > 0,
                    isOpen: isOpen,
                    chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                    rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
                });
            }
        });

        if (filesByCategory['unassigned']) {
            const files = filesByCategory['unassigned'];
            if (this.expandedSections['unassigned'] === undefined) {
                this.expandedSections['unassigned'] = true;
            }
            const isOpen = this.expandedSections['unassigned'];
            sections.push({
                id: 'unassigned',
                category: 'General Resources',
                files: files,
                hasFiles: true,
                isOpen: isOpen,
                chevronIcon: isOpen ? 'utility:chevrondown' : 'utility:chevronright',
                rightChevronIcon: isOpen ? 'utility:chevronup' : 'utility:chevrondown'
            });
        }

        return sections;
    }

    get hasResources() {
        return this.filteredResourcesList.length > 0;
    }

    // ----- Combined empty state -----
    get hasDownloads() {
        if (this.isReleasesView) return this.hasReleaseCards;
        if (this.isFirmwareView) return this.hasFirmware;
        return this.hasResources;
    }

    // ----- Event handlers -----
    handleDownloadsSubTabSelect(event) {
        this.downloadsSubTab = event.currentTarget.dataset.tab;
        this.searchTerm = '';
        this.searchKey = '';
    }

    toggleSection(event) {
        const sectionId = event.currentTarget.dataset.section;
        this.expandedSections = {
            ...this.expandedSections,
            [sectionId]: !this.expandedSections[sectionId]
        };
    }

    toggleSubSection(event) {
        const subId = event.currentTarget.dataset.id;
        this.expandedSubSections = {
            ...this.expandedSubSections,
            [subId]: !this.expandedSubSections[subId]
        };
    }

    handleDownload(event) {
        const url = event.currentTarget.dataset.url;
        if (url && url !== '#') {
            window.open(url, '_blank');
        }
    }

    handleWhatsNewOpen(event) {
        const articleId = event.currentTarget.dataset.id;
        console.log('handleWhatsNewOpen triggered. Article ID:', articleId);
        const article = this.articles.find(art => art.Id === articleId);
        if (article) {
            let formattedDate = '';
            if (article.Release_Date__c) {
                const d = new Date(article.Release_Date__c);
                formattedDate = d.toLocaleDateString('en-US', {
                    year: 'numeric',
                    month: 'long',
                    day: 'numeric'
                });
            }
            this.whatsNewTitle = "What's New in " + (article.Title__c || 'this release');
            this.whatsNewContent = article.Content__c || '<p>No release notes available.</p>';
            this.whatsNewReleasedDate = formattedDate;
            this.isWhatsNewModalOpen = true;
        } else {
            console.log('Article not found for id:', articleId);
        }
    }

    closeWhatsNewModal() {
        this.isWhatsNewModalOpen = false;
        this.whatsNewTitle = '';
        this.whatsNewContent = '';
        this.whatsNewReleasedDate = '';
    }

    handleSearchKeyChange(event) {
        this.searchTerm = event.target.value;
        window.clearTimeout(this.delayTimeout);
        this.delayTimeout = setTimeout(() => {
            this.searchKey = this.searchTerm;
        }, 300);
    }
}